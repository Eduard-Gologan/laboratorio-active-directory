# Fase 4: struttura di Active Directory

## Obiettivo

Organizzare utenti, computer e gruppi in unità organizzative (OU) e preparare i gruppi per i permessi.

## Unità organizzative

```
corp.internal
└── Azienda
    ├── Utenti
    │   ├── Amministrazione
    │   ├── Commerciale
    │   └── Tecnico
    ├── Computer
    ├── Server
    ├── Gruppi
    └── Admin
```

La OU `Disattivati` viene creata più tardi da `Remove-LabUser.ps1` (fase 9).

## Gruppi (modello AGDLP)

**A**ccount → gruppi **G**lobali → gruppi **D**omain **L**ocal → **P**ermessi.

| Gruppo globale (chi) | Gruppo locale di dominio (cosa) | Permesso |
|---|---|---|
| `GG_Amministrazione` | `DL_Share_Amministrazione_RW` | Modifica su `\\FS01\Amministrazione` |
| `GG_Commerciale` | `DL_Share_Commerciale_RW` | Modifica su `\\FS01\Commerciale` |
| `GG_Tecnico` | `DL_Share_Tecnico_RW` | Modifica su `\\FS01\Tecnico` |
| tutti e tre | `DL_Share_Comune_RW` | Modifica su `\\FS01\Comune` |

Quando cambia un permesso si modifica un solo gruppo, non decine di utenti.

## Account amministratore separato

`adm.mario.rossi` in OU `Admin`, membro di `Domain Admins`. Si usa solo per amministrare, mai per il lavoro di tutti i giorni.

I gruppi predefiniti di questo dominio hanno nomi inglesi (`Domain Admins`, `Domain Users`) anche con Windows in italiano.

## Verifica

```powershell
Get-ADOrganizationalUnit -Filter * | select DistinguishedName
Get-ADGroup -Filter 'Name -like "GG_*" -or Name -like "DL_*"' | select Name, GroupScope
Get-ADGroupMember DL_Share_Comune_RW
Get-ADPrincipalGroupMembership adm.mario.rossi | select Name
```

![Utenti e computer di AD: le OU sotto Azienda](../images/fase4-ou.png)

![OU Gruppi: 3 gruppi GG_ e 4 gruppi DL_Share_*_RW](../images/fase4-gruppi-agdlp.png)

## Problemi incontrati

- [7. OU create come gruppi e come oggetto computer](troubleshooting.md#7-ou-create-come-gruppi-e-come-oggetto-computer)
- [8. Account admin in `Administrators` invece di `Domain Admins`](troubleshooting.md#8-account-admin-aggiunto-a-administrators-invece-di-domain-admins)
