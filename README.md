# README

In deze repository bevinden zich diverse voorbeelden van pipelines voor data-projecten:

* Azure Data Factory met builds via npm
  * Bij deze aanpak is de "publish" button niet meer nodig in ADF
* SQL Database
* Azure Analysis Services / SSAS (TBD, nu te vinden onder 'onprem')

## Infra as Code

Daarnaast is hier een pipeline voor Infra as Code (IaC) met behulp van Terraform. Dit is een nogal monolitische opzet (Terraform is normaal veel meer modulair opgezet), maar geeft een goed beeld van de mogelijkheden.

Het mooie en krachtige aan Terraform is dat er een *state* wordt bijgehouden over je deployment. Dat zorgt ervoor dat (in tegenstelling tot de standaard ARM-templates vanuit Azure) ook *mutaties* aan je infrastructuur kunnen worden doorgevoerd.

* Resource Group
  * Blob store
    * Container “staging”
    * Firewall open
  * Data Lake store
    * Containers (file systems)
      * tempdata
      * staging
      * wwi-02
    * Inrichtende user wordt direct “Storage Blob Data Contributor” gemaakt
    * Firewall open
* Azure Key Vault
  * 2 standaard secrets ingevuld (niet secure uiteraard, maar voor poc-inrichting perfect)
  * Access policies get/set/delete/list voor inrichtende user
  * Access policies get/set/delete/list voor synapse
* Synapse workspace
  * Firewall voor Azure services open
  * Firewall voor de rest van de wereld open 🤡
  * Spark Pool (small, Spark 2.4, 3-4 counts, 15 min. shutdown)
  * SQL Pool (DW100c, let op! Deze blijft staan draaien)
  * SQL admin en Spark admin toegewezen aan inrichtende user en synapse
  * Managed VNet
  * Linked services naar
    * AKV
    * Data Lake Store
    * Blob store
