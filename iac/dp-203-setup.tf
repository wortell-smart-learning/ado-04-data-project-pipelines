terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "2.82.0"
    }
  }
}

provider "azurerm" {
  features {}
}

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "synapserg" {
  name     = var.resource_group_name
  location = var.location
}

resource "azurerm_storage_account" "synapseblob" {
  name                     = "asastore${var.suffix}"
  resource_group_name      = azurerm_resource_group.synapserg.name
  location                 = azurerm_resource_group.synapserg.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  is_hns_enabled           = "false"
  network_rules {
    default_action = "Allow"
  }
}

resource "azurerm_storage_container" "staging" {
  name                 = "staging"
  storage_account_name = azurerm_storage_account.synapseblob.name
}

resource "azurerm_storage_account" "synapsedatalake" {
  name                     = "asadls${var.suffix}"
  resource_group_name      = azurerm_resource_group.synapserg.name
  location                 = azurerm_resource_group.synapserg.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"
  is_hns_enabled           = "true"
  network_rules {
    default_action = "Allow"
  }
}

resource "azurerm_role_assignment" "blobdatacontributor_user" {
  scope                = azurerm_storage_account.synapsedatalake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_storage_data_lake_gen2_filesystem" "datalaketempdata" {
  name               = "tempdata"
  storage_account_id = azurerm_storage_account.synapsedatalake.id
  depends_on = [
    azurerm_role_assignment.blobdataowner_user
  ]
}

resource "azurerm_storage_data_lake_gen2_filesystem" "datalakestaging" {
  name               = "staging"
  storage_account_id = azurerm_storage_account.synapsedatalake.id
  depends_on = [
    azurerm_role_assignment.blobdataowner_user
  ]
}

resource "azurerm_storage_data_lake_gen2_filesystem" "datalakewwi" {
  name               = "wwi-02"
  storage_account_id = azurerm_storage_account.synapsedatalake.id
  depends_on = [
    azurerm_role_assignment.blobdataowner_user
  ]
}



resource "azurerm_synapse_workspace" "asaworkspace" {
  name                                 = "asaworkspace${var.suffix}"
  resource_group_name                  = azurerm_resource_group.synapserg.name
  location                             = azurerm_resource_group.synapserg.location
  storage_data_lake_gen2_filesystem_id = azurerm_storage_data_lake_gen2_filesystem.datalaketempdata.id
  sql_administrator_login              = var.sqlpool_user
  sql_administrator_login_password     = var.sql_password
  sql_identity_control_enabled         = true
  managed_virtual_network_enabled      = true
  
  aad_admin {
    login     = var.aad_admin
    object_id = data.azurerm_client_config.current.object_id
    tenant_id = data.azurerm_client_config.current.tenant_id
  }

  tags = {
    Env = "production"
  }
}

resource "azurerm_synapse_firewall_rule" "allow_azure_services" {
  name                 = "AllowAllWindowsAzureIps"
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  start_ip_address     = "0.0.0.0"
  end_ip_address       = "0.0.0.0"
}

resource "azurerm_synapse_firewall_rule" "allowAll" {
  name                 = "allowAll"
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  start_ip_address     = "0.0.0.0"
  end_ip_address       = "255.255.255.255"
  depends_on = [azurerm_synapse_firewall_rule.allow_azure_services]
}

resource "azurerm_synapse_role_assignment" "sqladmin" {
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  role_name            = "Synapse SQL Administrator"
  principal_id         = data.azurerm_client_config.current.object_id

  depends_on = [time_sleep.waitafterfirewall, azurerm_synapse_sql_pool.sqlpool ]
}

# Deze lijkt automatisch al aangezet te zijn (komt een foutmelding over dat die al bestaat)
# resource "azurerm_synapse_role_assignment" "workspaceadmin" {
#   synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
#   role_name            = "Synapse Administrator"
#   principal_id         = data.azurerm_client_config.current.object_id

#   depends_on = [azurerm_synapse_firewall_rule.allowAll]
# }

resource "time_sleep" "waitafterfirewall" {
  depends_on = [azurerm_synapse_firewall_rule.allowAll]
  create_duration = "30s"
}

resource "azurerm_synapse_spark_pool" "spark_pool_01" {
  name                 = "SparkPool01"
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  node_size_family     = "MemoryOptimized"
  node_size            = "Small"
  spark_version        = "2.4"

  auto_scale {
    max_node_count = 4
    min_node_count = 3
  }

  auto_pause {
    delay_in_minutes = 15
  }
}

resource "azurerm_synapse_role_assignment" "sparkadmin" {
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  role_name            = "Apache Spark Administrator"
  principal_id         = data.azurerm_client_config.current.object_id

  depends_on = [ time_sleep.waitafterfirewall, azurerm_synapse_spark_pool.spark_pool_01 ]
}

resource "azurerm_synapse_sql_pool" "sqlpool" {
  name                 = "SQLPool01"
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  sku_name             = "DW100c"
  create_mode          = "Default"
}

resource "azurerm_role_assignment" "blobdataowner_ws" {
  scope                = azurerm_storage_account.synapsedatalake.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_synapse_workspace.asaworkspace.identity[0].principal_id
}

resource "azurerm_role_assignment" "blobdataowner_user" {
  scope                = azurerm_storage_account.synapsedatalake.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "azurerm_key_vault" "akv" {
  name                = "asakeyvault${var.suffix}"
  location            = azurerm_resource_group.synapserg.location
  resource_group_name = azurerm_resource_group.synapserg.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"
}

resource "azurerm_key_vault_secret" "sqlpassword" {
  name         = "SqlPassword"
  value        = var.sql_password
  key_vault_id = azurerm_key_vault.akv.id
  # depends_on = [ azurerm_key_vault_access_policy.kvaccess_ws ]
  depends_on   = [azurerm_key_vault_access_policy.kvaccess_user, azurerm_key_vault_access_policy.kvaccess_ws]
}

resource "azurerm_key_vault_secret" "sqluserasa" {
  name         = "SQL-USER-ASA"
  value        = var.sql_password
  key_vault_id = azurerm_key_vault.akv.id
  # depends_on = [ azurerm_key_vault_access_policy.kvaccess_ws ]
  depends_on   = [azurerm_key_vault_access_policy.kvaccess_user, azurerm_key_vault_access_policy.kvaccess_ws]
}

# Dit gaat waarschijnlijk al automatisch (er kwam een foutmelding dat deze al bestaat)
resource "azurerm_key_vault_access_policy" "kvaccess_user" {
  key_vault_id = azurerm_key_vault.akv.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  secret_permissions = [
    "Get", "Set", "Delete", "List"
  ]
}

resource "azurerm_key_vault_access_policy" "kvaccess_ws" {
  key_vault_id = azurerm_key_vault.akv.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_synapse_workspace.asaworkspace.identity[0].principal_id

  secret_permissions = [
    "Get", "Set", "Delete", "List"
  ]
}

resource "azurerm_synapse_linked_service" "akv" {
  name                 = azurerm_key_vault.akv.name
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  type                 = "AzureKeyVault"
  type_properties_json = <<JSON
{
    "baseUrl": "https://${azurerm_key_vault.akv.name}.vault.azure.net/"
}
JSON
  depends_on = [ time_sleep.waitafterfirewall ]
}

resource "azurerm_synapse_integration_runtime_azure" "azureir" {
  name                 = "AzureIntegrationRuntime01"
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  location             = azurerm_resource_group.synapserg.location
  depends_on = [ time_sleep.waitafterfirewall ]
}

resource "azurerm_synapse_linked_service" "dls" {
  name                 = azurerm_storage_account.synapsedatalake.name
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  type                 = "AzureBlobFS"
  type_properties_json = <<JSON
{
    "url":"https://${azurerm_storage_account.synapsedatalake.name}.dfs.core.windows.net",
    "accountKey": {
        "type": "SecureString",
        "value":"${azurerm_storage_account.synapsedatalake.primary_access_key}"
    }
}
JSON
  depends_on = [ time_sleep.waitafterfirewall ]
}

resource "azurerm_synapse_linked_service" "sqlpool" {
  name                 = lower(azurerm_synapse_sql_pool.sqlpool.name)
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  type                 = "AzureSqlDW"
  type_properties_json = <<JSON
{
    "connectionString": "Integrated Security=False;Encrypt=True;Connection Timeout=30;Data Source=${azurerm_synapse_workspace.asaworkspace.name}.sql.azuresynapse.net;Initial Catalog=${azurerm_synapse_sql_pool.sqlpool.name};User ID=var.sqlpool_user",
    "password": {
        "type": "AzureKeyVaultSecret",
        "store": { 
            "referenceName": "${azurerm_synapse_linked_service.akv.name}",
            "type": "LinkedServiceReference"
        },
        "secretName": "${azurerm_key_vault_secret.sqluserasa.name}"
    }
}
JSON
  depends_on = [ time_sleep.waitafterfirewall ]
}

resource "azurerm_synapse_linked_service" "blob" {
  name                 = azurerm_storage_account.synapseblob.name
  synapse_workspace_id = azurerm_synapse_workspace.asaworkspace.id
  type                 = "AzureBlobStorage"
  type_properties_json = <<JSON
{
    "connectionString": "DefaultEndpointsProtocol=https;AccountName=${azurerm_storage_account.synapseblob.name};AccountKey=${azurerm_storage_account.synapseblob.primary_access_key};EndpointSuffix=core.windows.net;"
}
JSON
  depends_on = [ time_sleep.waitafterfirewall ]
}
