# Fase 7: criteri di gruppo (GPO)

## Obiettivo

Applicare regole a utenti e computer in modo centralizzato, senza toccare i singoli PC.

## GPO create

| GPO | Cosa fa | Collegata a |
|---|---|---|
| Default Domain Policy | Password di almeno 12 caratteri con complessità; blocco dopo 5 tentativi per 15 minuti | Dominio `corp.internal` |
| `GPO-Unita-Rete` | `S:` alla cartella del reparto (targeting per gruppo `GG_`), `T:` a `\\FS01\Comune` | OU `Azienda\Utenti` |
| `GPO-Messaggio-Accesso` | Avviso legale prima dell'accesso | OU `Azienda\Computer` |
| `GPO-Windows-Update` | Download e installazione automatici (opzione 4), ogni giorno alle 03:00 | OU `Azienda\Computer` |
| `GPO-Blocco-USB` | Vieta le memorie rimovibili USB | OU `Azienda\Utenti\Amministrazione` |

## Note

- Il criterio password del dominio funziona solo nella GPO collegata alla **radice del dominio** (Default Domain Policy).
- Le unità di rete usano le **Preferenze** (Configurazione utente → Preferenze → Impostazioni di Windows → Mapping unità) con **Destinazione a livello di elemento**: una sola GPO serve tutti e tre i reparti.
- Messaggio di accesso e Windows Update sono impostazioni del computer: vanno collegate alla OU dove si trova l'account computer di CLIENT01.

## Verifica

Su DC01:

```powershell
Get-GPO -All | select DisplayName
Get-ADDefaultDomainPasswordPolicy | select MinPasswordLength, LockoutThreshold, LockoutDuration
```

Atteso: 12 / 5 / 15 minuti.

![Gestione Criteri di gruppo: le 5 GPO collegate alle OU](../images/fase7-gpo.png)

Su CLIENT01 (fase 8), con un utente di dominio:

```cmd
gpupdate /force
gpresult /r
```

## Problemi incontrati

- [11. Criterio password modificato ma ancora con i valori predefiniti](troubleshooting.md#11-criterio-password-modificato-ma-get-addefaultdomainpasswordpolicy-mostra-i-valori-predefiniti)
