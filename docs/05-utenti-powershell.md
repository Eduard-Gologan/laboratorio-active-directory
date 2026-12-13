# Fase 5: creazione utenti con PowerShell

## Obiettivo

Creare 18 utenti da un file CSV, senza farlo a mano uno per uno.

## Script

[`scripts/New-LabUsers.ps1`](../scripts/New-LabUsers.ps1), per ogni riga del CSV:

- crea l'utente nella OU del suo reparto (`OU=<Reparto>,OU=Utenti,OU=Azienda,...`);
- lo aggiunge al gruppo `GG_<Reparto>`;
- imposta la password iniziale con cambio obbligatorio al primo accesso.

Caratteristiche:

- la password iniziale si digita all'avvio (`Read-Host -AsSecureString`): non è scritta nello script né nel CSV;
- gli utenti già esistenti vengono saltati, quindi lo script si può rilanciare;
- supporta `-WhatIf` per vedere cosa farebbe senza creare niente;
- riconosce da solo il separatore del CSV (virgola, punto e virgola o tabulazione) e si ferma se mancano le colonne o il CSV è vuoto.

## Dati

[`scripts/utenti.example.csv`](../scripts/utenti.example.csv): colonne `Nome, Cognome, Reparto, Ruolo`, 18 utenti di fantasia, 6 per reparto.

## Uso

```powershell
Copy-Item utenti.example.csv utenti.csv
.\New-LabUsers.ps1 -WhatIf
.\New-LabUsers.ps1
```

## Verifica

```powershell
Get-ADUser -Filter * -SearchBase "OU=Utenti,OU=Azienda,DC=corp,DC=internal" | Measure-Object
Get-ADGroupMember GG_Tecnico | select Name
```

Risultato: 18 utenti, 6 in ogni gruppo `GG_`.

![OU Tecnico con i 6 utenti creati dallo script](../images/fase5-utenti-tecnico.png)

## Problemi incontrati

- [9. Tutte le righe "non valide"](troubleshooting.md#9-new-labusersps1-tutte-le-righe-non-valide)
