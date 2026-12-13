# Fase 3: DHCP

## Obiettivo

Far assegnare a DC01 gli indirizzi ai client, al posto del DHCP di VirtualBox.

## Configurazione

| Voce | Valore |
|---|---|
| Ambito | `LAN-Lab`, `10.10.10.100` - `10.10.10.200` |
| Opzione 3 (router) | `10.10.10.1` |
| Opzione 6 (DNS) | `10.10.10.10` |
| Opzione 15 (dominio) | `corp.internal` |

## Passaggi

1. Installare il ruolo e autorizzare il server in Active Directory (un DHCP non autorizzato non assegna indirizzi in un dominio):

   ```powershell
   Install-WindowsFeature DHCP -IncludeManagementTools
   Add-DhcpServerInDC -DnsName dc01.corp.internal -IPAddress 10.10.10.10
   ```

2. Creare l'ambito e le opzioni:

   ```powershell
   Add-DhcpServerv4Scope -Name LAN-Lab -StartRange 10.10.10.100 -EndRange 10.10.10.200 -SubnetMask 255.255.255.0
   Set-DhcpServerv4OptionValue -ScopeId 10.10.10.0 -Router 10.10.10.1 -DnsServer 10.10.10.10 -DnsDomain corp.internal
   ```

## Verifica

```powershell
Get-DhcpServerInDC
Get-DhcpServerv4Scope
Get-DhcpServerv4Lease -ScopeId 10.10.10.0
```

Nella fase 8 CLIENT01 ha ricevuto `10.10.10.100` e compare tra i lease.

![Lease DHCP: 10.10.10.100 assegnato a CLIENT01.corp.internal](../images/fase3-dhcp-lease.png)
