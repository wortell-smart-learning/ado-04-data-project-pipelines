# CI / CD met Azure Data Factory v2

**Azure Data Factory v2** is de Microsoft ETL-oplossing voor de cloud.

## Globale stappen

Eigenlijk zijn er twee componenten belangrijk voor ADF:

* Deployment van ADF zelf
* Deployment van SSIS packages op een Integration Runtime (IR)

## Globale oplossing

Wanneer je **Azure Data Factory (ADF)** nu mét of zónder SSIS-IR wilt uitrollen, maakt in de basis niet heel veel uit. De workflow blijft in principe identiek:

![ADF CI/CD workflow](img/adf-workflow-git.png)
(bron: [https://docs.microsoft.com/en-us/azure/data-factory/continuous-integration-deployment#best-practices-for-cicd](https://docs.microsoft.com/en-us/azure/data-factory/continuous-integration-deployment#best-practices-for-cicd), cijfers door mij toegevoegd)

Om hier een concreet beeld bij te vormen, volgt hier een korte uitwerking van de casus zoals je deze kunt uitvoeren. Doe dit op een moment dat je er tijd voor hebt - het aanzetten van een Integration Runtime kost namelijk nogal veel tijd (ca. 30 min.). De nummers in de stappen hieronder corresponderen met het schema hierboven.

Het is goed om vooraf te bedenken dat de naam ADF voor zowel de ontwikkelomgeving wordt gebruikt als voor de omgeving waar de dataverplaatsing daadwerkelijk plaatsvindt. Vandaar dat je in stap 1 eerst een ADF aanmaakt, maar vervolgens in stap 3 hier ook de ontwikkeling in plaatsvindt.

1. Maak een ADF aan in de Azure Portal. Dit is je "development" ADF
2. Koppel een Git repository uit Azure DevOps
   * Klik in **Azure Portal** op de zojuist aangemaakte **ADF**
   * Open **Author & Monitor**  
![Author & Monitor](img/author-monitor.png)
   * Klik in de zojuist geopende tab op **Set up code repository**  
![Set up code repository](img/setup-code-repo.png)
   * Kies voor **Azure Devops Git**, en kies een project en Git repository waar je de ADF-definitie wilt opslaan
   * De ADF-definitie kun je vergelijken met je "broncode" voor je ADF, en bestaat uit een verzameling JSON-bestanden
   * Klik **Save**
3. Maak een "development" branch aan
   * Het scherm verandert nu, en vraagt je wat je *working branch* is. Als je repository dit zou toestaan, zou je hier direct een `main` branch kunnen gebruiken. In de [documentatie over CI / CD en Azure Data Factory](https://docs.microsoft.com/en-us/azure/data-factory/continuous-integration-deployment#best-practices-for-cicd) (zie ook het schema hierboven) wordt aangeraden om dit in aparte development-branches te doen.
   * In het venster **Select working branch**, kies **Create new**
   * Geef een naam op voor je **working branch**
   * Maak een eenvoudige Azure Data Factory, en test deze in je Dev-branch
   * Wanneer je een SSIS Integration Runtime wilt toevoegen, dan kan dat. Bedenk wel:
      * SSIS Integration Runtimes duren lang wat betreft opstarten (+/- 30 min.)
      * SSIS Integration Runtimes zijn niet zichtbaar vanuit je Azure Portal, maar kosten wel geld. Vergeet ze dus niet uit te zetten!
         * Wanneer je wat meer thuis bent in Azure kun je dit ook oplossen met een Automation Runbook waarin je via een script bijv. elke avond alle SSIS-IR's uitzet
      * Kies voor een '_v3' SSIS Integration Runtime wanneer je een *custom install* moet doen
   * Bekijk de resultaten van je ontwikkelde Azure Data Factory in Azure DevOps. Een voorbeeld van een ADF-definitie zie je hieronder  

> Hier is een klein voorbeeld van een ADF-definitie:  
> ![Voorbeeld van een ADF-definitie](img/adf-definitie.png)  
> Afhankelijk van de inhoud van je ADF zal deze er anders uitzien. De submappen (*dataset*, *integrationRuntime*, *linkedService*, *pipeline*) zullen echter niet veel anders zijn.

Je hebt nu in je "dev-branch" een ADF ontwikkeld (en enigszins getest). Deze kun je nu via een *pull request* integreren naar je main-branch, en vanuit je main-branch publiceren. Je doorloopt daarmee het schema vanaf linksboven (3 -> 2 -> 1).

4. Publiceer de Azure Data Factory vanuit de *collaboration* branch (main)
   * Er wordt nu een nieuwe branch aangemaakt met de naam `adf_publish`. Bekijk deze branch in 
   * Deze komt in de repository terecht die je hebt aangewezen bij het inrichten van je ADF
   * Je kunt deze gerust vergelijken met een **artifact**: het is een Azure Resource Manager (ARM)-template waarin instructies staan hoe een geautomatiseerde deployment kan plaatsvinden
   * Omdat we deze *artifact* nu al hebben, is er geen *build pipeline* meer nodig: er kan direct een Release Pipeline opgezet worden.
   * Wanneer je in **Azure Repos** de **adf_publish** branch bekijkt, kun je ook de *artifact* bekijken

![Voorbeeld van een ARM-template voor ADF](img/adf-arm-template.png)

Na de publicatie staat je oplossing automatisch "live" binnen je **development ADF**. Daarnaast heb je een ARM template gekregen om dezelfde uitrol te doen naar een andere omgeving. Deze bevindt zich in je *adf_publish* branch.

In de komende stappen gaan we de uitrol doen naar een *andere* ADF. We zullen deze hieronder de **productie ADF** noemen, om deze te scheiden van je **development ADF**.

5. Je kunt nu een **Release Pipeline** inrichten waarin de deployment naar diverse *stages* gedaan wordt. Doe dit met de volgende instellingen:
   * Artifact: direct uit Azure Repos Git  
![Artifact instellingen](img/artifact-instellen.png)
   * In elke *stage* waar je een deployment wilt doen:
      * **Agent pool**: Hosted
      * **Add task** Azure Resource Group Deployment
         * Maak verbinding met je Azure subscription
         * Action: Create or update resource group
         * Resource group: de Resource Group waarin de productie ADF aanwezig is (of moet komen)
         * Location: locatie waarin de productie ADF aanwezig is
         * Template location: linked artifact
         * Template: klik op de ellipsis (`...`) en blader naar `ARMTemplateForFactory.json`
         * Template parameters: blader naar `ARMTemplateParametersForFactory.json`
         * Deployment mode: Incremental
         * override template parameters: 
            * Hier stel je de zaken in die op je productie-omgeving anders zijn dan op je development-omgeving.
            * Ook "secrets" (wachtwoorden e.d.) staan niet in je ARM template opgeslagen, dus zul je hier opnieuw moeten invoeren.
            * Een eenvoudige editor met beschikbare parameters is te krijgen door op de ellipsis te klikken

Om je een idee te geven van de Template Parameters:

![Override template parameters voorbeeld](img/override-template-parameters.png)

Zoals je ziet, zijn de waarden hier bijna volledig ingevuld door variabelen. De variabelen zien er vervolgens als volgt uit:

![Variabelen in de ADF release](img/adfdeploy-variables.png)

6. Wanneer je de Release Pipeline hebt opgeslagen en een release uitvoert, wordt deze nu automatisch uitgerold naar de productie ADF.
7. Wanneer je dit werkend hebt voor één van de ADF's, is het eerst een goede zaak om te testen of alles ook daadwerkelijk werkt zoals verwacht:
   * Kan de pijplijn daadwerkelijk uitgevoerd worden?
   * Kloppen alle access keys, URL's, etc.?
   * Start de SSIS-IR correct?  
   Wanneer dit geen problemen oplevert, kun je met een eenvoudige **Clone** je Release-pipeline uitbreiden naar meerdere omgevingen.