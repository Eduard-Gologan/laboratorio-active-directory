# Registro dei problemi

Ogni problema incontrato durante il laboratorio: sintomo, causa, soluzione.

---

## Fase 1: preparazione

### 1. `VBoxManage.exe` non riconosciuto in PowerShell

- **Sintomo**:
  ```text
  &: Il termine 'C:\ProgramFiles\Oracle\VirtualBox\VBoxManage.exe' non è riconosciuto come nome di un cmdlet...
  ```
- **Causa**: percorso scritto a mano senza lo spazio (`ProgramFiles` invece di `Program Files`).
- **Soluzione**: usare la variabile d'ambiente invece di scrivere il percorso:
  ```powershell
  $vb = "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe"
  & $vb natnetwork list
  ```
- **Lezione**: nei percorsi con spazi usare le virgolette e, dove possibile, le variabili di sistema (`$env:ProgramFiles`).
- **Altra causa dello stesso errore**: comando lanciato dentro la VM. `VBoxManage` esiste solo sull'host (il PC
  con VirtualBox), non nelle macchine virtuali.

### 2. Alias `vbm` non funzionante

- **Sintomo**: prima `vbm: Il termine 'vbm' non è riconosciuto...`, poi
  `vbm: Non è possibile caricare il modulo 'C'.`
- **Causa**: prima l'alias non era stato creato (`Set-Alias` non eseguito); poi è stato creato con un percorso
  errato, che PowerShell ha interpretato come `modulo\comando`.
- **Soluzione**: controllare con `Get-Alias vbm | Format-List Definition`, rimuoverlo con `Remove-Item Alias:vbm`
  e usare la variabile `$vb` del punto 1.
- **Nota**: alias e variabili valgono solo nella finestra di PowerShell corrente.

### 3. Nella scheda di rete della VM non si può scegliere il nome della rete

- **Sintomo**: in *Impostazioni → Rete* il campo *Nome* non permette di selezionare `LabAD`.
- **Causa**: *Connessa a* era impostato su **NAT** (rete privata della singola VM) invece di
  **Rete con NAT** (*NAT Network*, condivisa tra le VM).
- **Soluzione**: *Connessa a* → **Rete con NAT**, *Nome* → `LabAD`. Da riga di comando, a VM spenta:
  ```powershell
  & $vb modifyvm DC01 --nic1 natnetwork --nat-network1 LabAD
  ```
- **Verifica**: `& $vb showvminfo DC01 --machinereadable | Select-String '^nic1|^natnet1'`
  deve mostrare `nic1="natnetwork"` e `natnet1="LabAD"`.

## Fase 2: controller di dominio

### 4. Installato AD LDS invece di AD DS

- **Sintomo**: in Server Manager compare "Configurazione necessaria per Active Directory Lightweight Directory
  Services" e manca il link "Alza di livello il server a controller di dominio".
- **Causa**: nella procedura guidata è stato spuntato **Active Directory Lightweight Directory Services** (AD LDS,
  directory LDAP per applicazioni, non crea un dominio) invece di **Servizi di dominio Active Directory** (AD DS).
- **Soluzione**: rimosso AD LDS e installato AD DS:
  ```powershell
  Uninstall-WindowsFeature ADLDS
  Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
  ```
- **Lezione**: AD DS = dominio (accesso utenti, computer, GPO); AD LDS = solo directory LDAP per applicazioni.
- **Seguito (fase 10)**: a fine laboratorio Server Manager mostrava ancora il ruolo AD LDS e
  `Get-WindowsFeature ADLDS` diceva `Installed`: la disinstallazione non era mai andata a buon fine. Rimosso con
  `Uninstall-WindowsFeature ADLDS` (`Success True`, riavvio non necessario). Verificare sempre con
  `Get-WindowsFeature` dopo aver aggiunto o tolto un ruolo.

### 5. `dcdiag /q` subito dopo la promozione: DFSREvent e SystemLog non superati

- **Sintomo**: `DC01 non ha superato il test DFSREvent` e `DC01 non ha superato il test SystemLog`, con eventi
  come `0xC0001B6F` (servizio netprofm / Gestore connessione rete terminato), `0x0000271A` (timeout registrazione
  DCOM), `0xC0001B76` (Estensioni e notifiche stampante contrassegnato come interattivo).
- **Causa**: i due test leggono gli eventi delle ultime 24 ore. Gli errori sono avvenuti durante la promozione e il
  riavvio (servizi fermati e riavviati, SYSVOL in fase di inizializzazione): normali su un DC appena creato.
- **Verifica che non sia un problema reale**:
  ```cmd
  net share
  dcdiag /test:sysvolcheck /test:advertising
  ```
  `net share` deve mostrare `SYSVOL` e `NETLOGON`; i due test devono risultare superati.
- **Soluzione**: nessuna azione. Rilanciare `dcdiag /q` dopo 24 ore: i due test passano quando gli eventi escono
  dalla finestra di controllo.

### 6. `nslookup 10.10.10.10` → `Non-existent domain` dopo aver creato la zona inversa

- **Sintomo**: `*** UnKnown non è in grado di trovare 10.10.10.10: Non-existent domain`.
- **Causa**: la zona inversa `10.10.10.in-addr.arpa` è stata creata dopo la promozione, quindi non conteneva
  ancora il record PTR di DC01 (il primo tentativo di `ipconfig /registerdns`, scritto male, aveva solo
  stampato la guida di `ipconfig`).
- **Soluzione**:
  ```cmd
  ipconfig /registerdns
  nslookup 10.10.10.10
  ```
  Risultato: `Nome: DC01.corp.internal`, `Address: 10.10.10.10`.
- **Nota**: `Server: UnKnown` / `Address: ::1` resta perché `nslookup` interroga il DNS IPv6 locale (`::1`),
  che non ha un record PTR. Non è un errore: la risoluzione funziona.

---

## Fase 4: struttura di Active Directory

### 7. OU create come gruppi e come oggetto computer

- **Sintomo**: in `Azienda`, `Utenti` e `Gruppi` risultano "Gruppo di sicurezza - Globale" e `Computer` risulta
  un oggetto computer; non compaiono nell'albero di sinistra e non si possono creare OU al loro interno.
- **Causa**: usati *Nuovo → Gruppo* e *Nuovo → Computer* invece di *Nuovo → Unità organizzativa*. Lo schema delle
  OU descrive contenitori, non gruppi.
- **Soluzione**: eliminati i tre oggetti e ricreati come unità organizzative.
- **Come riconoscerli**: colonna *Tipo* = "Unità organizzativa" e icona a cartella; solo le OU compaiono
  nell'albero di sinistra.

### 8. Account admin aggiunto a `Administrators` invece di `Domain Admins`

- **Sintomo**: `adm.mario.rossi` risulta membro di `Administrators` (`corp.internal/Builtin`) e non di
  `Domain Admins`; il gruppo `Admins. dominio` non esiste.
- **Causa**: nonostante Windows in italiano, i gruppi predefiniti di AD in questo dominio hanno i nomi inglesi
  (`Domain Users`, `Domain Admins`). `Administrators` di Builtin è il gruppo locale dei controller di dominio,
  non il gruppo standard degli amministratori del dominio.
- **Soluzione**: aggiunto l'utente a `Domain Admins` e tolto da `Administrators`.
- **Lezione**: verificare il nome reale dei gruppi predefiniti nel contenitore `Users` prima di usarli.

---

## Fase 5: creazione utenti con PowerShell

### 9. `New-LabUsers.ps1`: tutte le righe "non valide"

- **Sintomo**: `AVVISO: Riga non valida, saltata: "Giulia Bianchi Amministrazione Responsabile amministrativa"`
  per tutte le 18 righe; `Creati: 0 ... Errori: 18`.
- **Causa**: il CSV incollato nella VM era separato da tabulazioni (copiato da un'anteprima a tabella), non da
  virgole. `Import-Csv` con il separatore predefinito leggeva ogni riga come un'unica colonna, quindi `Nome`,
  `Cognome` e `Reparto` risultavano vuoti.
- **Soluzione**: lo script ora ricava il separatore dalla prima riga (virgola, punto e virgola o tabulazione) e si
  ferma con un errore chiaro se mancano le colonne `Nome, Cognome, Reparto, Ruolo`.
- **Lezione**: validare la struttura dell'input all'inizio, non riga per riga; Excel in italiano salva i CSV con `;`.

---

## Fase 6: file server FS01

### 10. Password di `adm.mario.rossi` dimenticata prima del join di FS01

- **Sintomo**: per `Add-Computer -DomainName corp.internal -Credential CORP\adm.mario.rossi` serviva la password
  dell'account admin, ma non era stata salvata.
- **Soluzione**: reimpostata da DC01 con
  `Set-ADAccountPassword -Identity adm.mario.rossi -Reset -NewPassword (Read-Host -AsSecureString)`
  (più `Unlock-ADAccount` se bloccato). Poi il join è riuscito e l'accesso a FS01 come `CORP\adm.mario.rossi` funziona.
- **Lezione**: salvare ogni password nel password manager appena creata. Un admin di dominio può reimpostare
  la password degli altri account; se si perde anche quella di `Administrator` serve il ripristino DSRM.

---

## Fase 7: criteri di gruppo (GPO)

### 11. Criterio password modificato ma `Get-ADDefaultDomainPasswordPolicy` mostra i valori predefiniti

- **Sintomo**: dopo aver modificato la Default Domain Policy, la verifica restituiva ancora
  `MinPasswordLength 7` e `LockoutThreshold 0`.
- **Causa**: il comando legge gli attributi dell'oggetto dominio, che il DC aggiorna solo quando applica la GPO
  (ogni 5 minuti sui DC). Altre cause possibili: modifica fatta nella Default Domain Controllers Policy o in
  `secpol.msc`, oppure senza la spunta "Definisci l'impostazione del criterio".
- **Soluzione**: `gpupdate /force` su DC01, oppure
  `Set-ADDefaultDomainPasswordPolicy -Identity corp.internal -MinPasswordLength 12 -LockoutThreshold 5 -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00`.
  Verifica: 12 / 5 / 15 minuti.
- **Lezione**: il criterio password del dominio vale solo dalla GPO collegata alla radice del dominio; dopo una
  modifica, forzare l'aggiornamento prima di verificare.

---

## Fase 8: client (CLIENT01)

### 12. CLIENT01 (Windows 11, EFI) resta con lo schermo nero all'avvio

- **Sintomo**: VM in esecuzione ma schermo nero anche dopo il riavvio; lo screenshot da VBoxManage dava
  `Unsupported resolution for screen shot: 0x0`.
- **Causa**: il log (`VirtualBox VMs\CLIENT01\Logs\VBox.log`) si fermava a `EFI: debug point DXE_AP`, cioè
  all'avvio delle CPU secondarie nel firmware EFI. VirtualBox usa Hyper-V come motore
  (`HM: HMR3Init: Attempting fall back to NEM: VT-x is not available`) e con EFI + 2 CPU il firmware si blocca.
  DC01 e FS01 usano BIOS e non hanno il problema; Windows 11 invece richiede EFI.
- **Primo tentativo (scartato)**: con 1 CPU il firmware parte, ma l'installazione si ferma con
  "Il processore deve avere due o più core" e `BypassCPUCheck` non salta il controllo sui core.
- **Soluzione**: VM spenta, Impostazioni → Sistema → firmware **BIOS** al posto di UEFI (Secure Boot spento),
  Processore → 2 CPU. All'avvio dell'installazione l'errore diventa "Il PC deve supportare TPM 2.0 / l'avvio
  protetto": Maiusc+F10 e
  `reg add HKLM\SYSTEM\Setup\LabConfig /v BypassTPMCheck /t REG_DWORD /d 1 /f` e
  `reg add HKLM\SYSTEM\Setup\LabConfig /v BypassSecureBootCheck /t REG_DWORD /d 1 /f`, poi Indietro → Avanti.
  Al codice Product Key: "Non ho un codice Product Key". L'installazione procede.
- **Nota**: se il tasto a "Press any key to boot from CD or DVD" non viene premuto in tempo, con disco vuoto compare
  `BdsDxe: No bootable option or device was found` (EFI): premere un tasto e scegliere il DVD nel Boot Manager.
- **Poi**: a ogni riavvio la VM ripartiva dal DVD (`BIOS: Booting from CD-ROM...` nel log) e l'installazione
  ricominciava, fino al messaggio "Hai avviato un aggiornamento ed eseguito l'avvio dal supporto di installazione".
  Soluzione: Dispositivi → Unità ottiche → Rimuovi disco dal lettore virtuale, poi "Sì".
- **Lezione**: con lo schermo nero leggere il `VBox.log` della VM: l'ultima riga dice dove si ferma l'avvio.
  In un lab TPM e Secure Boot non servono; CLIENT01 gira senza, documentato qui.

### 13. Utente di prova bloccato al primo accesso da CLIENT01

- **Sintomo**: `CORP\giulia.bianchi` rifiutata più volte, poi "account bloccato" (la GPO 1 blocca dopo 5 tentativi).
- **Causa**: al prompt `Read-Host -AsSecureString` erano finiti 13 caratteri non voluti (probabilmente un incolla
  dagli appunti condivisi), quindi la password reimpostata era sconosciuta. In più gli incolla lunghi nella VM
  venivano troncati (`Set-ADAccountPas...`), lasciando comandi incompleti.
- **Soluzione**: su DC01 di nuovo `$pw = Read-Host -AsSecureString "Nuova password"` digitando a mano, poi
  `'giulia.bianchi','andrea.costa' | % { Set-ADAccountPassword $_ -Reset -NewPassword $pw; Unlock-ADAccount $_ }`.
- **Lezione**: il testo tra virgolette di `Read-Host` è solo la domanda: la password si scrive dopo, al prompt.
  Comandi su una riga sola e corti quando si incolla in una VM. Il blocco account conferma che la GPO 1 funziona.

### 14. Unità `S:` e `T:` non mappate su CLIENT01

- **Sintomo**: `gpresult /r` mostrava `GPO-Unita-Rete` applicata e l'utente in `GG_Amministrazione`, ma `net use`
  era vuoto. Nel registro Applicazioni (`Get-WinEvent ... ProviderName -like '*Drive Maps*'`):
  `0x80070043 Impossibile trovare il nome della rete` per `\\FS01\Amministrazione` e `\\FS01\Comune`.
- **Causa 1**: FS01 era spenta (stato salvato per liberare RAM).
- **Causa 2**: anche accesa, su FS01 `Get-SmbShare` mostrava solo `ADMIN$`, `C$`, `IPC$` e `C:\Condivisioni` non
  esisteva: lo script della fase 6 non era mai stato eseguito lì (incolla troncato o lanciato sulla VM sbagliata).
- **Soluzione**: rieseguito su FS01 riga per riga: `md` delle 4 cartelle, `icacls` con permessi solo a
  SYSTEM / Administrators / `DL_Share_*_RW` (Modifica), `New-SmbShare ... -FolderEnumerationMode AccessBased`.
- **Lezione**: verificare ogni fase con un comando che ne mostri il risultato (`Get-SmbShare`) prima di passare
  alla successiva; il registro eventi del client dice esattamente perché una preferenza GPO fallisce.
- **Seguito**: il giorno dopo `net share` su DC01 mostrava le 4 condivisioni in `C:\Condivisioni`: lo script della
  fase 6 era stato lanciato sul DC invece che su FS01. Vanno tolte da DC01 (`Remove-SmbShare`, poi la cartella),
  lasciando intatte quelle di FS01.

### 15. `dcdiag /q` dopo uno spegnimento brusco di DC01

- **Sintomo**: DFSREvent e SystemLog non superati; eventi `0x80001778` "Precedente arresto del sistema inatteso" e
  `0x00000029` "Riavvio del sistema senza un regolare arresto".
- **Causa**: la VM era stata chiusa con "Spegni la macchina" (equivale a staccare la spina).
- **Soluzione**: nessuna; gli altri test passano e `net share` mostra SYSVOL e NETLOGON. Da allora spegnimento con
  "Invia il segnale di spegnimento" o `Stop-Computer`, nell'ordine CLIENT01 → FS01 → DC01.

---

## Fase 10: backup e ripristino

### 16. DC01 riavviato in modalità DSRM senza conoscere la password DSRM

- **Sintomo**: dopo `bcdedit /set safeboot dsrepair` e riavvio, l'accesso `.\Administrator` richiede la password
  DSRM scelta alla promozione (fase 2), che non era stata salvata; il link "Reimposta password" serve solo con un
  disco di reimpostazione creato prima.
- **Causa**: saltato il passo di controllo `ntdsutil "set dsrm password" ...` prima del riavvio.
- **Soluzione**: ISO di Server 2022 montata nel DVD di DC01, avvio dal DVD → Avanti → Ripristina il computer →
  Risoluzione dei problemi → Prompt dei comandi → `bcdedit /deletevalue {default} safeboot` ("Operazione
  completata"), ISO smontata e riavvio normale. Poi `ntdsutil "set dsrm password" "reset password on server null" q q`
  da sessione normale e nuovo tentativo.
- **Lezione**: la password DSRM è l'unica chiave per il ripristino di AD: va salvata alla promozione e verificata
  prima di averne bisogno. Il ripristino di Windows dal DVD permette di correggere la configurazione di avvio.

---

### Nota: VirtualBox più lento con Hyper-V attivo

- **Osservazione**: `HypervisorPresent: True` sull'host (Windows 11 Home con Integrità della memoria / VBS).
  VirtualBox usa l'API di Hyper-V e le VM girano più lente (icona della tartaruga verde).
- **Scelta**: lasciato così; per un laboratorio le prestazioni bastano e la protezione dell'host resta attiva.
