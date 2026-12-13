# Scenari da helpdesk (fase 9)

Le sei richieste più comuni che arrivano all'helpdesk in una piccola azienda, simulate nel laboratorio
`corp.internal`. Per ognuna: la richiesta come arriverebbe dall'utente, la diagnosi, la soluzione dalla grafica
e il comando PowerShell equivalente, la verifica.

Tutti i comandi si eseguono su **DC01** (modulo `ActiveDirectory`) come amministratore del dominio, tranne dove
indicato. Nomi e utenti sono di fantasia.

| # | Richiesta | Strumento principale |
|---|---|---|
| 1 | "Il mio account è bloccato" | `Unlock-ADAccount` |
| 2 | "Ho dimenticato la password" | `Set-ADAccountPassword -Reset` |
| 3 | "Domani arriva un nuovo collega" | `scripts/New-LabUsers.ps1` |
| 4 | "Un dipendente ha lasciato l'azienda" | `scripts/Remove-LabUser.ps1` |
| 5 | "Ho cancellato un utente per errore" | Cestino di Active Directory |
| 6 | "Non vedo l'unità di rete" | `gpresult`, gruppi, registro eventi |

---

## 1. Utente bloccato dopo troppi tentativi

**Richiesta**: "Al PC mi dice che l'account è bloccato."

**Perché succede**: la Default Domain Policy blocca l'account dopo **5** password sbagliate, per **15** minuti
(fase 7). Nel laboratorio è successo davvero a `giulia.bianchi` al primo accesso da CLIENT01
(vedi [troubleshooting n. 13](troubleshooting.md)).

**Diagnosi**

```powershell
Get-ADUser giulia.bianchi -Properties LockedOut, BadLogonCount, LockoutTime |
    Select-Object Name, LockedOut, BadLogonCount, LockoutTime
Search-ADAccount -LockedOut | Select-Object Name, SamAccountName   # tutti gli account bloccati
```

**Soluzione dalla grafica**: Utenti e computer di Active Directory → tasto destro sul dominio → **Trova** →
utente → Proprietà → scheda **Account** → spunta **Sblocca account** → OK.

**PowerShell**

```powershell
Unlock-ADAccount -Identity giulia.bianchi
```

**Verifica**: `LockedOut` torna `False`. Prima di sbloccare, chiedere all'utente se ricorda la password: se no,
si passa allo scenario 2, altrimenti si blocca di nuovo dopo altri 5 tentativi.

---

## 2. Password dimenticata

**Richiesta**: "Non ricordo più la password."

**Prima di tutto**: verificare l'identità di chi chiama (in azienda: richiamata all'interno o conferma del
responsabile). Un reset fatto a chiunque lo chieda è la via più comune per rubare un account.

**Soluzione dalla grafica**: Utenti e computer di AD → tasto destro sull'utente → **Reimposta password** →
nuova password temporanea, spunta **"L'utente deve cambiare la password all'accesso successivo"** e
**"Sblocca l'account dell'utente"** → OK.

**PowerShell**

```powershell
$pw = Read-Host -AsSecureString "Password temporanea"   # la password si scrive al prompt, non nel comando
Set-ADAccountPassword -Identity giulia.bianchi -Reset -NewPassword $pw
Set-ADUser -Identity giulia.bianchi -ChangePasswordAtLogon $true
Unlock-ADAccount -Identity giulia.bianchi
```

**Verifica**

```powershell
Get-ADUser giulia.bianchi -Properties PasswordLastSet, pwdLastSet |
    Select-Object Name, PasswordLastSet, pwdLastSet   # pwdLastSet = 0: cambio obbligatorio attivo
```

**Note dal laboratorio**: la password temporanea deve rispettare il criterio del dominio (almeno 12 caratteri e
complessità), altrimenti il comando dà errore. Nel lab è servito anche per l'amministratore `adm.mario.rossi`,
la cui password non era stata salvata ([troubleshooting n. 10](troubleshooting.md)).

---

## 3. Nuovo assunto

**Richiesta**: "Lunedì entra Chiara Fontana nel commerciale, come addetta vendite."

**Soluzione**: si aggiunge una riga a un CSV e si usa lo script della fase 5, che crea l'utente nell'OU del
reparto, imposta reparto e ruolo, obbliga il cambio password al primo accesso e lo mette nel gruppo `GG_` giusto.
Dal gruppo arrivano da soli cartella di reparto (`S:`), cartella comune (`T:`) e GPO.

```powershell
'Nome,Cognome,Reparto,Ruolo' | Set-Content C:\Scripts\nuovo.csv -Encoding UTF8
'Chiara,Fontana,Commerciale,Addetta vendite' | Add-Content C:\Scripts\nuovo.csv -Encoding UTF8
.\New-LabUsers.ps1 -CsvPath .\nuovo.csv -WhatIf   # prima la prova
.\New-LabUsers.ps1 -CsvPath .\nuovo.csv
```

**Dalla grafica** (alternativa manuale): OU `Azienda\Utenti\Commerciale` → Nuovo → Utente → nome, accesso
`chiara.fontana`, password temporanea con cambio obbligatorio → Proprietà → **Membro di** → Aggiungi
`GG_Commerciale`. Più lento e facile da sbagliare per molti utenti: per questo esiste lo script.

**Verifica**

```powershell
Get-ADUser chiara.fontana -Properties Department, MemberOf | Select-Object Name, Department, MemberOf
```

Risultato: `Creato: chiara.fontana (Commerciale)`, reparto `Commerciale`, membro di `GG_Commerciale`.

![Nuovo assunto](../images/fase9-scenario3-nuovo-assunto.png)

**Nota**: lo script controlla l'intestazione del CSV prima di creare qualsiasi cosa. Nel lab un errore di
battitura (`Repato`) è stato fermato con "Colonne mancanti nel CSV: Reparto".

---

## 4. Dipendente che lascia l'azienda

**Richiesta**: "Luca Ferrari dell'amministrazione ha finito oggi."

**Perché non si cancella subito**: l'account può servire per accedere ai suoi file, per un controllo o se la
persona rientra. Si **disattiva** e si mette da parte.

**PowerShell** (`scripts/Remove-LabUser.ps1`): disattiva l'account, lo toglie da tutti i gruppi (resta solo
`Domain Users`, gruppo primario), scrive data, operatore e gruppi tolti nella descrizione e lo sposta nell'OU
`Azienda\Disattivati` (creata se manca).

```powershell
.\Remove-LabUser.ps1 -SamAccountName luca.ferrari -WhatIf
.\Remove-LabUser.ps1 -SamAccountName luca.ferrari
```

**Dalla grafica** (gli stessi passi a mano): tasto destro sull'utente → **Disabilita account**; Proprietà →
**Membro di** → rimuovere i gruppi tranne Domain Users; scheda **Generale** → Descrizione; tasto destro →
**Sposta** → `Disattivati`.

**Verifica**

```powershell
Get-ADUser luca.ferrari -Properties Description, MemberOf |
    Select-Object Enabled, DistinguishedName, Description, MemberOf
```

Risultato: `Enabled False`, in `OU=Disattivati`, descrizione
"Disattivato il 2026-12-12 da Administrator. Gruppi: GG_Amministrazione", nessun gruppo.

![Dipendente uscito](../images/fase9-scenario4-dipendente-uscito.png)

---

## 5. Utente cancellato per errore

**Richiesta**: "Ho cancellato per sbaglio l'account di Sara Romano."

**Prerequisito (una sola volta)**: il **Cestino di Active Directory** deve essere già attivo *prima* della
cancellazione. Attivarlo è **irreversibile** (non si può più disattivare), ma non ha controindicazioni.

```powershell
Enable-ADOptionalFeature 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target corp.internal
Get-ADOptionalFeature -Filter * | Select-Object Name, EnabledScopes   # EnabledScopes non vuoto = attivo
```

**Simulazione**

```powershell
Remove-ADUser sara.romano
```

**Soluzione dalla grafica**: **Centro di amministrazione di Active Directory** (`dsac.exe`) → `corp (locale)`
→ **Deleted Objects** → tasto destro sull'utente → **Ripristina**.

**PowerShell**

```powershell
Get-ADObject -Filter "SamAccountName -eq 'sara.romano'" -IncludeDeletedObjects | Restore-ADObject
```

**Verifica**

```powershell
Get-ADUser sara.romano -Properties MemberOf | Select-Object DistinguishedName, Enabled, MemberOf
```

Risultato: di nuovo in `OU=Amministrazione`, attiva, ancora membro di `GG_Amministrazione`. Il Cestino recupera
l'oggetto **con tutti gli attributi e i gruppi**, password compresa: l'utente non si accorge di nulla.

![Cestino di AD](../images/fase9-scenario5-cestino-ad.png)

**Senza Cestino**: bisognerebbe ripristinare dal backup con un ripristino autorevole in modalità DSRM, molto più
lungo (vedi fase 10).

---

## 6. "Non vedo l'unità di rete"

**Richiesta**: "Sul PC non c'è più la cartella del mio reparto (S:)."

È il caso reale del laboratorio: `giulia.bianchi` su CLIENT01 non aveva né `S:` né `T:`
([troubleshooting n. 14](troubleshooting.md)). Diagnosi dal più semplice al più specifico, sul **client**,
con l'utente collegato:

1. **Il server risponde?**

   ```powershell
   Test-Path \\FS01\Amministrazione
   ```

2. **La GPO arriva e l'utente è nel gruppo giusto?**

   ```powershell
   gpresult /r      # "Oggetti Criteri di gruppo applicati" deve contenere GPO-Unita-Rete
   whoami /groups | findstr GG_
   ```

3. **Perché la mappatura fallisce?** Le preferenze GPO scrivono il motivo nel registro Applicazioni:

   ```powershell
   Get-WinEvent -LogName Application -MaxEvents 100 |
       Where-Object ProviderName -like '*Drive Maps*' | Format-List TimeCreated, Message
   ```

4. **Riprovare**: `gpupdate /force`, poi **disconnettersi e rientrare** (le unità mappate si applicano
   all'accesso).

**Cosa è emerso nel lab**: `gpresult` mostrava la GPO applicata e l'utente in `GG_Amministrazione`, quindi
gruppi e GPO erano a posto. Il registro eventi diceva `0x80070043 Impossibile trovare il nome della rete`:
FS01 era spenta e, una volta accesa, non aveva le condivisioni (lo script della fase 6 era finito su DC01).
Ricreate le condivisioni su FS01, dopo un nuovo accesso `S:` e `T:` sono comparse.

![gpresult dell'utente](../images/fase8-gpresult-utente.png)
![Unità mappate](../images/fase8-unita-rete-amministrazione.png)

**Lezione**: `gpresult` dice *se* la GPO arriva, il registro eventi dice *perché* non funziona.
