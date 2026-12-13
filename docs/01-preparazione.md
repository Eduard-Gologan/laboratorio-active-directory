# Fase 1: preparazione

## Obiettivo

Preparare l'host e la rete virtuale che collega le tre VM.

## Scelte

| Cosa | Scelta | Motivo |
|---|---|---|
| Hypervisor | VirtualBox 7.2 | Gratuito; Windows 11 Home non ha Hyper-V Manager |
| Server | Windows Server 2022 Standard (valutazione, 180 giorni) | Versione di valutazione gratuita e legale per un lab |
| Client | Windows 11 Enterprise (valutazione, 90 giorni) | Edizione che si unisce a un dominio |
| Rete | NAT Network `LabAD` 10.10.10.0/24 | Le VM si vedono tra loro ed escono su Internet |

L'host ha Hyper-V/VBS attivo (Integrità della memoria), quindi VirtualBox usa il motore NEM e le VM sono più lente.
Ho scelto di lasciarlo attivo: la protezione dell'host vale più delle prestazioni del lab.

## Passaggi

1. Installare VirtualBox e scaricare le due ISO dal Microsoft Evaluation Center.
2. Creare la rete con il DHCP di VirtualBox **disattivato**, perché il DHCP lo farà DC01:

   ```powershell
   $vb = "$env:ProgramFiles\Oracle\VirtualBox\VBoxManage.exe"
   & $vb natnetwork add --netname LabAD --network 10.10.10.0/24 --enable --dhcp off
   ```

3. Collegare ogni VM: Impostazioni → Rete → *Connessa a* **Rete con NAT**, *Nome* `LabAD`.

## Verifica

```powershell
& $vb natnetwork list
```

Deve mostrare `LabAD`, rete `10.10.10.0/24`, DHCP disattivato.

## Problemi incontrati

- [1. `VBoxManage.exe` non riconosciuto](troubleshooting.md#1-vboxmanageexe-non-riconosciuto-in-powershell)
- [2. Alias `vbm` non funzionante](troubleshooting.md#2-alias-vbm-non-funzionante)
- [3. Non si può scegliere il nome della rete](troubleshooting.md#3-nella-scheda-di-rete-della-vm-non-si-può-scegliere-il-nome-della-rete)
