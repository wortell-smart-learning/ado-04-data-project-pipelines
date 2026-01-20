variable "suffix" {
    type = string
    description = "To make resource names unique, this suffix is added after every resource name"
}

variable "resource_group_name" {
    type = string
    description = "Name of resource group"
    default = "synapse"
}

variable "location" {
    type = string
    description = "Location of resource group"
    default = "westeurope"
}

variable "sqlpool_user" {
    type = string
    description = "Admin user for the SQL Pool"
    default = "asasqladmin"
}

variable "sql_password" {
    type = string
    description = "Password to use with SQL Database and SQL Pools"
    default = "<<FILL IN PASSWORD OF ADMIN SQL USER >>"
}

variable "aad_admin" {
    type = string
    description = "AAD admin for Synapse"
    default = "koos.van.strien@wortellsmartlearning.onmicrosoft.com"
}