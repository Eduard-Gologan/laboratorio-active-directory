# Laboratorio Windows Server e Active Directory

Ho ricostruito in VirtualBox la rete Windows di una piccola azienda e l'ho gestita come un sistemista di una PMI:

- dominio Active Directory con DNS e DHCP;
- file server con permessi per reparto;
- 5 GPO;
- utenti creati e disattivati con PowerShell;
- 6 scenari da helpdesk;
- prova di backup e ripristino del controller di dominio.

Il registro dei problemi reali che ho incontrato, con causa e soluzione, è in [docs/troubleshooting.md](docs/troubleshooting.md).

## Architettura

```
                    Internet
                       |
        [ VirtualBox NAT Network "LabAD" ]
        10.10.10.0/24 - gateway 10.10.10.1 - DHCP di VirtualBox disattivato
                       |
     +-----------------+-----------------+
     |                 |                 |
   DC01              FS01             CLIENT01
   10.10.10.10       10.10.10.11      DHCP (10.10.10.100-200)
   AD DS, DNS,       File server      Windows 11 Enterprise
   DHCP              4 condivisioni   nel dominio
```

| Macchina | Sistema | Ruolo | vCPU / RAM / Disco |
|---|---|---|---|
| DC01 | Windows Server 2022 Standard (eval) | Controller di dominio, DNS, DHCP | 2 / 4 GB / 60 GB + 20 GB per il backup |
| FS01 | Windows Server 2022 Standard (eval) | File server | 2 / 2 GB / 50 GB |
| CLIENT01 | Windows 11 Enterprise (eval) | PC di un dipendente | 2 / 4 GB / 64 GB |

**Dominio**: `corp.internal` (NetBIOS `CORP`). Il suffisso `.internal` è riservato alle reti private e non va in conflitto con domini reali.

### Struttura di Active Directory

```
corp.internal
└── Azienda
    ├── Utenti                GPO-Unita-Rete
    │   ├── Amministrazione   GPO-Blocco-USB
    │   ├── Commerciale
    │   └── Tecnico
    ├── Computer              GPO-Messaggio-Accesso, GPO-Windows-Update
    ├── Server
    ├── Gruppi                GG_<Reparto>  →  DL_Share_<Reparto>_RW   (AGDLP)
    ├── Admin                 adm.mario.rossi (Domain Admins, account separato)
    └── Disattivati           creata da Remove-LabUser.ps1
```

### Tecnologie

| Ambito | Strumenti |
|---|---|
| Virtualizzazione | VirtualBox 7.2, NAT Network, istantanee |
| Identità | AD DS, unità organizzative, gruppi AGDLP, Cestino di Active Directory |
| Rete | DNS (zona diretta e inversa, server d'inoltro), DHCP (ambito e opzioni 3/6/15) |
| File server | Condivisioni SMB, permessi NTFS solo ai gruppi, enumerazione basata sull'accesso (ABE) |
| Criteri | Default Domain Policy (12 caratteri, blocco dopo 5 tentativi per 15 min), GPP con targeting per gruppo |
| Automazione | PowerShell (modulo ActiveDirectory), `-WhatIf` / `SupportsShouldProcess` |
| Backup | Windows Server Backup (`wbadmin`), ripristino dello stato del sistema in DSRM |

## Struttura del repository

```
.
├── README.md
├── Laboratorio-Active-Directory.md   # piano del progetto in 10 fasi
├── docs/
│   ├── 01-preparazione.md … 08-client.md, 10-backup-ripristino.md   # una pagina per fase
│   ├── helpdesk.md                   # fase 9: 6 scenari, richiesta, diagnosi, soluzione grafica e PowerShell
│   └── troubleshooting.md            # 16 problemi reali, divisi per fase
├── scripts/
│   ├── New-LabUsers.ps1              # crea utenti da CSV: OU del reparto, gruppo, cambio password
│   ├── Remove-LabUser.ps1            # disattiva, toglie dai gruppi, sposta in Disattivati
│   └── utenti.example.csv            # 18 utenti di fantasia
└── images/                           # screenshot delle fasi 2-10
```

## Setup e riproducibilità

### Prerequisiti

- PC con 16 GB di RAM (con 8 GB bastano 2 VM accese alla volta) e circa 150 GB liberi.
- VirtualBox 7.x.
- ISO di valutazione dal Microsoft Evaluation Center: Windows Server 2022 (180 giorni) e Windows 11 Enterprise (90 giorni).

### Passaggi

1. Crea la rete delle VM (sul PC host):

   ```powershell
   & "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe" natnetwork add --netname LabAD --network 10.10.10.0/24 --enable --dhcp off
   ```

2. **DC01**: installa Windows Server, imposta l'IP `10.10.10.10` e installa AD DS con una nuova foresta:

   ```powershell
   Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
   Install-ADDSForest -DomainName corp.internal -DomainNetbiosName CORP -InstallDns
   ```

3. **DHCP** su DC01: ambito `10.10.10.100-200`, gateway `10.10.10.1`, DNS `10.10.10.10`. Poi autorizza il server in AD.
4. **Struttura AD**: crea le OU e i gruppi `GG_` / `DL_Share_*_RW` come nello schema sopra.
5. **Utenti**: copia `utenti.example.csv` in `utenti.csv` e lancia prima la prova a vuoto:

   ```powershell
   .\New-LabUsers.ps1 -WhatIf
   .\New-LabUsers.ps1
   ```

   Lo script chiede la password iniziale all'avvio con `Read-Host -AsSecureString`. Nessuna password è salvata nei file.
6. **FS01**: uniscilo al dominio e crea le condivisioni `Amministrazione`, `Commerciale`, `Tecnico`, `Comune` con ABE attivo.
7. **GPO**: password e blocco account, unità `S:`/`T:`, messaggio di accesso, blocco USB, Windows Update.
8. **CLIENT01**: installa Windows 11 e uniscilo al dominio (vedi la nota su BIOS/TPM in Troubleshooting).
9. Dopo ogni fase crea un'istantanea delle VM.

Il piano completo è in [Laboratorio-Active-Directory.md](Laboratorio-Active-Directory.md). Il dettaglio di ogni fase:

| Fase | Documento |
|---|---|
| 1 | [Preparazione: VirtualBox e rete](docs/01-preparazione.md) |
| 2 | [Controller di dominio DC01](docs/02-domain-controller.md) |
| 3 | [DHCP](docs/03-dhcp.md) |
| 4 | [Struttura di Active Directory e AGDLP](docs/04-struttura-ad.md) |
| 5 | [Creazione utenti con PowerShell](docs/05-utenti-powershell.md) |
| 6 | [File server FS01](docs/06-file-server.md) |
| 7 | [Criteri di gruppo (GPO)](docs/07-gpo.md) |
| 8 | [Client CLIENT01](docs/08-client.md) |
| 9 | [Scenari da helpdesk](docs/helpdesk.md) |
| 10 | [Backup e ripristino](docs/10-backup-ripristino.md) |

## Verifica e risultati

```powershell
dcdiag /q                                    # salute del DC
Get-ADUser -Filter * -SearchBase "OU=Utenti,OU=Azienda,DC=corp,DC=internal" | Measure-Object
Get-DhcpServerv4Lease -ScopeId 10.10.10.0    # CLIENT01 con 10.10.10.100
gpresult /r                                  # sul client: GPO applicate all'utente
```

| Prova | Risultato |
|---|---|
| Accesso di `giulia.bianchi` (Amministrazione) da CLIENT01 | `S:` → Amministrazione, `T:` → Comune, messaggio legale all'accesso |
| Un utente di un altro reparto apre `\\FS01\Tecnico` | "Autorizzazioni insufficienti": accesso negato |
| Dipendente uscito (`Remove-LabUser.ps1`) | Account disattivato, gruppi rimossi e annotati nella descrizione, spostato in `Disattivati` |
| Utente cancellato per errore | Recuperato dal Cestino di AD con i suoi gruppi |
| Backup dello stato del sistema di DC01 | **13 min 30 s** su un disco dedicato `E:` |
| Ripristino di un'OU cancellata, in DSRM | **circa 9 min** più i riavvii, OU e utente tornati |

Gli screenshot sono in [images/](images/), per esempio [GPO applicate](images/fase8-gpresult-utente.png), [accesso negato](images/fase8-accesso-negato.png) e [ripristino dello stato del sistema](images/fase10-ripristino-stato-sistema.png).

## Troubleshooting

Tre dei 16 problemi documentati in [docs/troubleshooting.md](docs/troubleshooting.md):

| Problema | Causa | Soluzione |
|---|---|---|
| CLIENT01 resta con lo schermo nero all'avvio | Con Hyper-V attivo sull'host, VirtualBox usa il motore NEM e il firmware EFI si blocca (`DXE_AP`) | VM in BIOS con 2 CPU; nel setup di Windows 11 si saltano i controlli TPM e Secure Boot con le chiavi `LabConfig` (`BypassTPMCheck`, `BypassSecureBootCheck`) |
| Unità `S:` e `T:` non mappate | FS01 era spenta e le condivisioni non esistevano (comando incollato troncato nella VM) | Ricreate le condivisioni su FS01, poi verifica con `Get-SmbShare` e `gpresult /r` |
| DC01 si riavvia in DSRM senza conoscere la password DSRM | `bcdedit /set safeboot dsrepair` lasciato attivo | Dal prompt di ripristino dell'ISO: `bcdedit /deletevalue {default} safeboot`, poi reimpostata la password con `ntdsutil` |

## Sicurezza

- Nel repository non ci sono password: gli script le chiedono a runtime e le ho salvate in un password manager.
- I nomi degli utenti sono di fantasia. Il CSV reale (`utenti.csv`) resta fuori dal repository: c'è solo `utenti.example.csv`.
- Le amministrazioni si fanno con un account dedicato (`adm.mario.rossi`), separato dall'utente quotidiano.
