# Fase 10: backup e ripristino

## Obiettivo

Fare il backup dello stato del sistema di DC01, cancellare un'unità organizzativa e recuperarla dal backup. Misurare i tempi.

Il Cestino di AD (fase 9) recupera singoli oggetti cancellati. Il backup dello stato del sistema serve quando il Cestino non basta: Cestino non attivo, oggetti oltre i 180 giorni, database AD danneggiato.

## Preparazione

1. Aggiungere a DC01 un secondo disco virtuale da 20 GB, inizializzarlo e formattarlo come `E:` con etichetta `Backup`.
2. Creare un oggetto di prova da cancellare dopo il backup:

   ```powershell
   New-ADOrganizationalUnit -Name Test-Ripristino -Path "OU=Azienda,DC=corp,DC=internal"
   New-ADUser -Name "Utente Prova" -Path "OU=Test-Ripristino,OU=Azienda,DC=corp,DC=internal"
   ```

3. Installare Windows Server Backup:

   ```powershell
   Install-WindowsFeature Windows-Server-Backup
   ```

## Backup

```cmd
wbadmin start systemstatebackup -backuptarget:E: -quiet
wbadmin get versions
```

Durata: **13 min 30 s**. Screenshot: [fase10-backup-stato-sistema](../images/fase10-backup-stato-sistema.png).

## Simulazione del guasto

```powershell
Set-ADOrganizationalUnit "OU=Test-Ripristino,OU=Azienda,DC=corp,DC=internal" -ProtectedFromAccidentalDeletion $false
Remove-ADOrganizationalUnit "OU=Test-Ripristino,OU=Azienda,DC=corp,DC=internal" -Recursive -Confirm:$false
```

`Get-ADUser "Utente Prova"` → `Impossibile trovare l'oggetto directory`. Screenshot: [fase10-ou-cancellata](../images/fase10-ou-cancellata.png).

## Ripristino

Il database di AD si ripristina solo con AD fermo, cioè in **modalità ripristino servizi directory** (DSRM).

1. Verificare di conoscere la password DSRM, altrimenti reimpostarla prima del riavvio:

   ```cmd
   ntdsutil "set dsrm password" "reset password on server null" q q
   ```

2. Riavviare in DSRM e accedere come `.\Administrator` con la password DSRM:

   ```cmd
   bcdedit /set safeboot dsrepair
   shutdown /r /t 0
   ```

3. Ripristinare con la versione mostrata da `wbadmin get versions`:

   ```cmd
   wbadmin start systemstaterecovery -version:<versione> -quiet
   ```

4. **Prima** di confermare il riavvio, togliere la modalità DSRM, altrimenti il server ripartirebbe ancora in DSRM:

   ```cmd
   bcdedit /deletevalue safeboot
   ```

Durata del ripristino: **circa 9 minuti**, più i riavvii. Screenshot: [fase10-ripristino-stato-sistema](../images/fase10-ripristino-stato-sistema.png).

Questo è un ripristino **non autorevole**. Con un solo DC va bene. Con più DC, gli altri reinvierebbero la cancellazione: servirebbe un ripristino autorevole (`ntdsutil` → `authoritative restore`).

## Verifica

Dopo il riavvio normale:

```powershell
Get-ADUser -SearchBase "OU=Test-Ripristino,OU=Azienda,DC=corp,DC=internal" -Filter * | select Name
```

Risultato: `Utente Prova`. L'OU e l'utente sono tornati.

Alla fine l'OU di prova è stata cancellata di nuovo. Il Cestino di AD la conserva per 180 giorni.

## Problemi incontrati

- [16. DC01 in DSRM senza la password DSRM](troubleshooting.md#16-dc01-riavviato-in-modalità-dsrm-senza-conoscere-la-password-dsrm)
