# Fase 6: file server (FS01)

## Obiettivo

Un file server con una cartella per reparto, dove ognuno apre e vede solo le cartelle del proprio gruppo.

## Configurazione

| Voce | Valore |
|---|---|
| VM | Windows Server 2022, 2 vCPU, 2 GB RAM, disco 50 GB, firmware BIOS |
| Dominio | unito a `corp.internal`, account computer in OU `Azienda\Server` |
| Condivisioni | `Amministrazione`, `Commerciale`, `Tecnico`, `Comune` in `C:\Condivisioni` |

## Permessi

| Livello | Chi | Permesso |
|---|---|---|
| NTFS | `SYSTEM`, `Administrators` | Controllo completo |
| NTFS | `DL_Share_<Cartella>_RW` | Modifica |
| Condivisione | `Authenticated Users` | Modifica |

I permessi NTFS vanno **solo ai gruppi**, mai ai singoli utenti. Il permesso effettivo è il più restrittivo tra NTFS e condivisione, quindi a decidere è NTFS.

L'**enumerazione basata sull'accesso** (ABE) nasconde le cartelle che l'utente non può aprire.

## Passaggi

1. Unire FS01 al dominio con l'account amministratore:

   ```powershell
   Add-Computer -DomainName corp.internal -Credential CORP\adm.mario.rossi -Restart
   ```

2. Su **FS01** (non su DC01), per ogni cartella: crearla, togliere i permessi ereditati, dare Modifica al gruppo `DL_`, condividerla con ABE. Esempio per Tecnico:

   ```powershell
   md C:\Condivisioni\Tecnico
   icacls C:\Condivisioni\Tecnico /inheritance:r /grant "SYSTEM:(OI)(CI)F" "Administrators:(OI)(CI)F" "CORP\DL_Share_Tecnico_RW:(OI)(CI)M"
   New-SmbShare -Name Tecnico -Path C:\Condivisioni\Tecnico -ChangeAccess "Authenticated Users" -FolderEnumerationMode AccessBased
   ```

Le quote disco con FSRM (facoltative) non sono state fatte.

## Verifica

```powershell
hostname
Get-SmbShare | select Name, Path, FolderEnumerationMode
icacls C:\Condivisioni\Tecnico
```

Prima di tutto `hostname` deve dire `FS01`.

![Get-SmbShare su FS01: 4 condivisioni in C:\Condivisioni con AccessBased](../images/fase6-condivisioni.png)

## Problemi incontrati

- [10. Password di `adm.mario.rossi` dimenticata](troubleshooting.md#10-password-di-admmariorossi-dimenticata-prima-del-join-di-fs01)
- [14. Condivisioni mai create su FS01 (create per errore su DC01)](troubleshooting.md#14-unità-s-e-t-non-mappate-su-client01)
