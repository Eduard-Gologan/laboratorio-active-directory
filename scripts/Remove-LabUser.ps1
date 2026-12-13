<#
.SYNOPSIS
    Disattiva l'account di un dipendente che lascia l'azienda (scenario helpdesk 4).
.DESCRIPTION
    Disattiva l'account, lo toglie da tutti i gruppi (tranne il gruppo primario Domain Users, che AD non
    permette di togliere), annota data, operatore e gruppi nella descrizione e lo sposta nell'OU
    Azienda\Disattivati (creata se manca). L'account non viene cancellato: si può riattivare o eliminare dopo.
.EXAMPLE
    .\Remove-LabUser.ps1 -SamAccountName luca.ferrari -WhatIf
    .\Remove-LabUser.ps1 -SamAccountName luca.ferrari
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$SamAccountName
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

$dominio = Get-ADDomain
$ouAzienda = "OU=Azienda,$($dominio.DistinguishedName)"
$ouDisattivati = "OU=Disattivati,$ouAzienda"

$utente = Get-ADUser -Filter "SamAccountName -eq '$SamAccountName'" -Properties MemberOf
if (-not $utente) { throw "Utente '$SamAccountName' non trovato." }
if ($utente.DistinguishedName -like "*,$ouDisattivati") { throw "'$SamAccountName' è già in Disattivati." }

if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$ouDisattivati'")) {
    if ($PSCmdlet.ShouldProcess($ouDisattivati, 'Crea OU')) {
        New-ADOrganizationalUnit -Name 'Disattivati' -Path $ouAzienda
    }
}

$gruppi = @($utente.MemberOf | ForEach-Object { (Get-ADGroup -Identity $_).Name })

if ($PSCmdlet.ShouldProcess($SamAccountName, "Disattiva, togli da $($gruppi.Count) gruppi ($($gruppi -join ', ')), sposta in Disattivati")) {
    Disable-ADAccount -Identity $utente
    foreach ($g in $utente.MemberOf) {
        Remove-ADGroupMember -Identity $g -Members $utente -Confirm:$false
    }
    # I gruppi restano scritti nella descrizione: servono se la persona rientra o per un controllo.
    $nota = "Disattivato il $(Get-Date -Format 'yyyy-MM-dd') da $env:USERNAME. Gruppi: $($gruppi -join ', ')"
    Set-ADUser -Identity $utente -Description $nota
    # Spostamento per ultimo: cambia il DistinguishedName dell'oggetto.
    Move-ADObject -Identity $utente.DistinguishedName -TargetPath $ouDisattivati

    Write-Host "$SamAccountName disattivato, tolto da $($gruppi.Count) gruppi e spostato in Disattivati."
}
