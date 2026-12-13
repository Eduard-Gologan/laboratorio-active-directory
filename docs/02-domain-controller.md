# Fase 2: controller di dominio (DC01)

## Obiettivo

Creare il primo controller di dominio della foresta `corp.internal`, con il DNS integrato in AD.

## Configurazione

| Voce | Valore |
|---|---|
| VM | 2 vCPU, 4 GB RAM, disco 60 GB, firmware BIOS |
| Nome | `DC01` |
| IP | `10.10.10.10/24`, gateway `10.10.10.1`, DNS `127.0.0.1` dopo la promozione |
| Dominio | `corp.internal`, NetBIOS `CORP` |
| Server d'inoltro DNS | `1.1.1.1`, `8.8.8.8` |

## Passaggi

1. Installare Windows Server 2022 con Esperienza desktop, impostare l'IP statico e rinominare in `DC01`.
2. Installare **Servizi di dominio Active Directory** (AD DS, non AD LDS) e promuovere il server:

   ```powershell
   Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
   Install-ADDSForest -DomainName corp.internal -DomainNetbiosName CORP -InstallDns
   ```

   Durante la promozione si sceglie la **password DSRM**: va salvata subito nel password manager.
   Serve per il ripristino della fase 10.
3. DNS: creare la zona inversa `10.10.10.x` e impostare i server d'inoltro.
4. Registrare il record PTR di DC01:

   ```cmd
   ipconfig /registerdns
   ```

## Verifica

```powershell
dcdiag /q
nslookup dc01.corp.internal
nslookup 10.10.10.10
Get-ADDomain | select DNSRoot, NetBIOSName
```

`nslookup 10.10.10.10` deve rispondere `DC01.corp.internal`.

![Server Manager con i ruoli AD DS, DNS, DHCP e Servizi file](../images/fase2-server-manager.png)

![Gestore DNS: zona diretta corp.internal e zona inversa 10.10.10.in-addr.arpa](../images/fase2-dns-zone.png)

## Problemi incontrati

- [4. Installato AD LDS invece di AD DS](troubleshooting.md#4-installato-ad-lds-invece-di-ad-ds)
- [5. `dcdiag /q` dopo la promozione: DFSREvent e SystemLog](troubleshooting.md#5-dcdiag-q-subito-dopo-la-promozione-dfsrevent-e-systemlog-non-superati)
- [6. `nslookup 10.10.10.10` → `Non-existent domain`](troubleshooting.md#6-nslookup-10101010--non-existent-domain-dopo-aver-creato-la-zona-inversa)
