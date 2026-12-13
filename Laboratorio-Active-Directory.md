# Progetto: laboratorio Windows Server e Active Directory

## Obiettivo

Costruire in macchine virtuali la rete Windows di una piccola azienda: dominio Active Directory, DNS e DHCP,
file server con permessi per reparto e criteri di gruppo (GPO). Poi gestirla come farebbe un sistemista:
creazione utenti in automatico, richieste tipiche dell'helpdesk, backup e ripristino.

**Cosa dimostra a chi ti seleziona**: che sai fare il lavoro quotidiano di un sistemista nelle PMI italiane,
che usano quasi tutte Windows e Active Directory. Completa il tuo homelab, che è tutto Linux.

**Durata stimata**: 1-2 settimane, lavorando qualche ora al giorno.

---

## Requisiti

| Cosa | Dettaglio |
|---|---|
| Virtualizzazione | **VirtualBox** (gratuito). Windows 11 Home non ha Hyper-V |
| RAM del PC | 16 GB consigliati (8 GB bastano tenendo accese 2 VM alla volta) |
| Disco | circa 150 GB liberi |
| Windows Server 2025 | versione di valutazione gratuita di 180 giorni, dal Microsoft Evaluation Center |
| Windows 11 Enterprise | versione di valutazione gratuita di 90 giorni, dal Microsoft Evaluation Center |

Le versioni di valutazione sono gratuite e legali per un laboratorio.

---

## Architettura

```
                 Internet
                    |
          [ VirtualBox NAT Network ]
          rete 10.10.10.0/24, DHCP di VirtualBox DISATTIVATO
                    |
   +----------------+----------------+
   |                |                |
 DC01             FS01            CLIENT01
 10.10.10.10      10.10.10.11     DHCP (10.10.10.100-200)
 AD DS, DNS,      File server     Windows 11 Enterprise
 DHCP             condivisioni    nel dominio
 Windows Server   Windows Server
```

| Macchina | Ruolo | RAM | Disco |
|---|---|---|---|
| DC01 | Controller di dominio, DNS, DHCP | 2-4 GB | 60 GB |
| FS01 | File server | 2 GB | 60 GB |
| CLIENT01 | PC di un dipendente | 4 GB | 60 GB |

**Nome del dominio**: `corp.internal` (`.internal` è riservato all'uso nelle reti private, quindi non va in
conflitto con domini reali).

---

## Fasi del progetto

Dopo ogni fase fai uno **snapshot** delle VM: se qualcosa si rompe, torni indietro in un minuto.

### Fase 1: preparazione
- Installa VirtualBox e scarica le due ISO di valutazione.
- Crea una NAT Network `10.10.10.0/24` con il DHCP di VirtualBox disattivato: il DHCP lo farà il tuo server.

### Fase 2: controller di dominio (DC01)
- Installa Windows Server, assegna IP statico `10.10.10.10` e rinomina la macchina in `DC01`.
- Installa il ruolo AD DS e crea una nuova foresta `corp.internal`.
- DNS: controlla la zona diretta, crea la zona inversa `10.10.10.x` e imposta i server d'inoltro (es. 1.1.1.1).
- **Verifica**: `dcdiag`, `nslookup dc01.corp.internal`, `Get-ADDomain`.

### Fase 3: DHCP
- Installa il ruolo DHCP su DC01 e autorizzalo in Active Directory.
- Ambito `10.10.10.100-10.10.10.200`, gateway della NAT Network, DNS `10.10.10.10`, dominio `corp.internal`.
- **Verifica**: il client riceve un indirizzo (`ipconfig /all`) e compare tra i lease.

### Fase 4: struttura di Active Directory
- Unità organizzative:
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
- Gruppi secondo il modello **AGDLP**: gruppi globali per reparto (`GG_Amministrazione`) inseriti in gruppi
  locali di dominio per i permessi (`DL_Share_Amministrazione_RW`).
- Un account amministratore separato dal tuo utente normale (buona pratica di sicurezza).

### Fase 5: creazione utenti in automatico (PowerShell)
- Un file `utenti.csv` con 15-20 utenti di fantasia: nome, cognome, reparto, ruolo.
- Uno script `New-LabUsers.ps1` che per ogni riga:
  - crea l'utente nell'unità organizzativa del suo reparto;
  - lo aggiunge al gruppo del reparto;
  - imposta una password iniziale con cambio obbligatorio al primo accesso.
- **Verifica**: `Get-ADUser -Filter * -SearchBase "OU=Utenti,OU=Azienda,DC=corp,DC=internal"`.

### Fase 6: file server (FS01)
- Unisci FS01 al dominio.
- Crea le cartelle condivise `Amministrazione`, `Commerciale`, `Tecnico` e `Comune`.
- Permessi NTFS assegnati **solo ai gruppi**, mai ai singoli utenti.
- Attiva l'enumerazione basata sull'accesso: ognuno vede solo le cartelle che può aprire.
- Facoltativo: quote disco con FSRM.

### Fase 7: criteri di gruppo (GPO)
| GPO | Cosa fa | Applicata a |
|---|---|---|
| Password e blocco account | lunghezza minima, blocco dopo 5 tentativi errati | tutto il dominio |
| Unità di rete | collega `S:` alla cartella del proprio reparto | utenti, filtrata per gruppo |
| Sfondo e messaggio di accesso | avviso legale all'accesso | computer |
| Blocco chiavette USB | vieta le memorie USB | reparto Amministrazione |
| Windows Update | orario di installazione degli aggiornamenti | computer |

- **Verifica**: `gpresult /r` sul client e `gpupdate /force`.

### Fase 8: client (CLIENT01)
- Installa Windows 11 Enterprise e uniscilo al dominio; spostalo nell'unità organizzativa `Computer`.
- Accedi con utenti di reparti diversi e controlla unità di rete, permessi e GPO.

### Fase 9: scenari da helpdesk
Simula e documenta le richieste più comuni, ognuna con i passaggi e il comando PowerShell equivalente:
1. Utente bloccato dopo troppi tentativi: sbloccare l'account.
2. Password dimenticata: reset con cambio obbligatorio.
3. Nuovo assunto: creazione con lo script della fase 5.
4. Dipendente che lascia l'azienda: script `Remove-LabUser.ps1` che disattiva l'account, lo toglie dai gruppi
   e lo sposta in un'unità organizzativa `Disattivati`.
5. Utente cancellato per errore: recupero con il **Cestino di Active Directory**.
6. Un utente non vede l'unità di rete: diagnosi con `gpresult` e controllo dei gruppi.

### Fase 10: backup e ripristino
- Backup dello stato del sistema di DC01 con Windows Server Backup.
- Prova di ripristino: cancella un'unità organizzativa e recuperala. Documenta i tempi.

---

## Cosa mettere su GitHub

```
ad-lab/
├── README.md               # obiettivo, schema della rete, cosa hai imparato
├── docs/
│   ├── 01-preparazione.md
│   ├── 02-domain-controller.md
│   ├── ...                 # una pagina per fase, con screenshot
│   ├── helpdesk.md         # gli scenari della fase 9
│   └── troubleshooting.md  # problemi reali incontrati e come li hai risolti
├── scripts/
│   ├── New-LabUsers.ps1
│   ├── Remove-LabUser.ps1
│   └── utenti.example.csv
└── images/                 # screenshot di Utenti e computer di AD, GPO, condivisioni
```

**Sicurezza**: nel repository niente password vere. Usa nomi di fantasia e un file `.example` per i dati.

**Il registro dei problemi** (`troubleshooting.md`) è la parte che piace di più a chi seleziona, come nel tuo
homelab: scrivi ogni errore incontrato, la causa e la soluzione.

---

## Comandi di verifica utili

```powershell
dcdiag                                   # salute del controller di dominio
Get-ADDomain; Get-ADForest               # informazioni sul dominio
Get-DhcpServerv4Lease -ScopeId 10.10.10.0
Get-ADUser -Filter * | Measure-Object    # quanti utenti
Get-ADGroupMember GG_Tecnico
gpresult /r                              # GPO applicate (sul client)
Get-SmbShare; Get-Acl \\FS01\Tecnico     # condivisioni e permessi
```

---

## Riga per il CV, a progetto finito

> **Laboratorio Windows Server e Active Directory**: dominio con DNS, DHCP e file server in VirtualBox;
> unità organizzative e gruppi secondo il modello AGDLP, 5 GPO, creazione e disattivazione degli utenti con
> PowerShell, scenari di helpdesk documentati, backup e ripristino del controller di dominio.
