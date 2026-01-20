# Power BI in CI/CD

Met **Power BI** is er eigenlijk geen sprake van een *build*: uiteindelijk is het bestand dat je via een (grafische) editor bewerkt identiek aan het bestand wat je naar welke omgeving dan ook brengt.

Ook is het goed om na te denken over het formaat van Power BI bestanden: met name als er data in het bestand staat kan dit snel groot worden, en dat maakt versiebeheer er niet sneller op (concreet: een pull waarbij je 1 GB moet ophalen ivm Power BI bestanden, duurt simpelweg een stuk langer om te downloaden). Je zou dit natuurlijk kunnen ondervangen met één aparte Power BI repository.

Wat betreft de release van Power BI bestanden zijn er diverse release componenten op de Azure DevOps Marketplace beschikbaar. Vrijwel allemaal hebben ze wel vrij veel rechten nodig op je Azure-omgeving. Een component waar je naar zou kunnen kijken is bijvoorbeeld [Power BI Actions](https://marketplace.visualstudio.com/items?itemName=maikvandergaag.maikvandergaag-power-bi-actions) van Maik van der Gaag. 

Wanneer je dit inricht, is het handig om iemand met voldoende kennis en rechten binnen Azure bij de hand te hebben: je moet een **Azure AD App** gaan [registreren en rechten hiervoor uitdelen](https://docs.microsoft.com/en-us/power-bi/developer/register-app).
