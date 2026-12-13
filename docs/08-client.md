# Fase 8: client (CLIENT01)

## Obiettivo

Un PC di un dipendente nel dominio, per controllare dal punto di vista dell'utente DHCP, GPO, unità di rete e permessi.

## Configurazione

| Voce | Valore |
|---|---|
| Sistema | Windows 11 Enterprise (valutazione) |
| VM | 2 vCPU, 4 GB RAM, disco 64 GB, firmware **BIOS** |
| IP | da DHCP: `10.10.10.100` |
| Dominio | unito a `corp.internal`, account computer in OU `Azienda\Computer` |

Windows 11 richiede EFI, TPM 2.0 e Secure Boot. Con Hyper-V attivo sull'host il firmware EFI di VirtualBox si blocca, quindi CLIENT01 gira in BIOS. In installazione ho saltato i controlli con le chiavi `LabConfig`. Dettagli nel [problema 12](troubleshooting.md#12-client01-windows-11-efi-resta-con-lo-schermo-nero-allavvio).

## Passaggi

1. Installare Windows 11 (in BIOS, con `BypassTPMCheck` e `BypassSecureBootCheck`) e rimuovere il DVD prima del riavvio.
2. Controllare l'indirizzo: `ipconfig /all` deve mostrare `10.10.10.100` e DNS `10.10.10.10`.
3. Unire al dominio e spostare l'account computer:

   ```powershell
   Add-Computer -DomainName corp.internal -Credential CORP\adm.mario.rossi -Restart
   ```

   Su DC01: `Get-ADComputer CLIENT01 | Move-ADObject -TargetPath "OU=Computer,OU=Azienda,DC=corp,DC=internal"`.
4. Accedere con utenti di reparti diversi (`CORP\giulia.bianchi`, `CORP\andrea.costa`).

## Risultati

| Prova | Risultato | Screenshot |
|---|---|---|
| Messaggio legale prima dell'accesso | Compare | [fase8-messaggio-accesso](../images/fase8-messaggio-accesso.png) |
| 5 password sbagliate | Account bloccato (la GPO password funziona) | - |
| GPO applicate all'utente | `gpresult /r` mostra `GPO-Unita-Rete` e i gruppi | [fase8-gpresult-utente](../images/fase8-gpresult-utente.png) |
| Unità di rete Amministrazione | `S:` → `\\FS01\Amministrazione`, `T:` → `\\FS01\Comune` | [fase8-unita-rete-amministrazione](../images/fase8-unita-rete-amministrazione.png) |
| Unità di rete Tecnico | `S:` → `\\FS01\Tecnico`, `T:` → `\\FS01\Comune` | [fase8-unita-rete-tecnico](../images/fase8-unita-rete-tecnico.png) |
| Cartella di un altro reparto | "Autorizzazioni insufficienti per accedere a `\\FS01\Tecnico`" | [fase8-accesso-negato](../images/fase8-accesso-negato.png) |

## Problemi incontrati

- [12. Schermo nero all'avvio (EFI)](troubleshooting.md#12-client01-windows-11-efi-resta-con-lo-schermo-nero-allavvio)
- [13. Utente bloccato al primo accesso](troubleshooting.md#13-utente-di-prova-bloccato-al-primo-accesso-da-client01)
- [14. Unità `S:` e `T:` non mappate](troubleshooting.md#14-unità-s-e-t-non-mappate-su-client01)
- [15. `dcdiag` dopo uno spegnimento brusco](troubleshooting.md#15-dcdiag-q-dopo-uno-spegnimento-brusco-di-dc01)
