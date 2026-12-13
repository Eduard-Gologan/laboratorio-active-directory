<#
.SYNOPSIS
    Crea gli utenti del laboratorio corp.internal a partire da un file CSV.

.DESCRIPTION
    Per ogni riga del CSV (colonne Nome, Cognome, Reparto, Ruolo):
      - crea l'utente nell'OU del reparto (OU=<Reparto>,OU=Utenti,OU=Azienda,...);
      - lo aggiunge al gruppo GG_<Reparto>;
      - imposta la password iniziale con cambio obbligatorio al primo accesso.
    Gli utenti che esistono già vengono saltati, quindi lo script si può rilanciare.
    La password iniziale viene chiesta all'avvio: non è scritta nello script.

.PARAMETER CsvPath
    Percorso del file CSV. Predefinito: utenti.csv nella cartella dello script.

.EXAMPLE
    .\New-LabUsers.ps1 -WhatIf
    Mostra cosa farebbe, senza creare niente.

.EXAMPLE
    .\New-LabUsers.ps1 -CsvPath C:\Scripts\utenti.csv
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$CsvPath = (Join-Path $PSScriptRoot 'utenti.csv')
)

Import-Module ActiveDirectory -ErrorAction Stop

$reparti   = 'Amministrazione', 'Commerciale', 'Tecnico'
$dominio   = Get-ADDomain
$baseUtenti = "OU=Utenti,OU=Azienda,$($dominio.DistinguishedName)"

# Nome account: nome.cognome, minuscolo, senza accenti, spazi o apostrofi, max 20 caratteri (limite di sAMAccountName).
function ConvertTo-NomeAccount([string]$Nome, [string]$Cognome) {
    $testo = "$Nome.$Cognome".ToLower().Normalize([Text.NormalizationForm]::FormD)
    $testo = -join ($testo.ToCharArray() | Where-Object {
        [Globalization.CharUnicodeInfo]::GetUnicodeCategory($_) -ne 'NonSpacingMark'
    })
    $testo = $testo -replace '[^a-z0-9.]', ''
    if ($testo.Length -gt 20) { $testo = $testo.Substring(0, 20) }
    return $testo
}

if (-not (Test-Path $CsvPath)) { throw "File CSV non trovato: $CsvPath" }
# Separatore ricavato dall'intestazione: virgola, punto e virgola (Excel in italiano) o tabulazione (copia da tabella).
$intestazione = Get-Content -Path $CsvPath -Encoding UTF8 -TotalCount 1
$separatore = ',', ';', "`t" | Where-Object { $intestazione.Contains($_) } | Select-Object -First 1
if (-not $separatore) { throw "Separatore non riconosciuto nella prima riga del CSV: $intestazione" }
$righe = @(Import-Csv -Path $CsvPath -Encoding UTF8 -Delimiter $separatore)
if ($righe.Count -eq 0) { throw "Il CSV contiene solo l'intestazione: nessun utente da creare." }

$mancanti = 'Nome', 'Cognome', 'Reparto', 'Ruolo' | Where-Object { $_ -notin $righe[0].PSObject.Properties.Name }
if ($mancanti) { throw "Colonne mancanti nel CSV: $($mancanti -join ', '). Intestazione letta: $intestazione" }

$password = Read-Host -AsSecureString 'Password iniziale per i nuovi utenti'

$creati = 0; $saltati = 0; $errori = 0
foreach ($r in $righe) {
    $nome = "$($r.Nome)".Trim(); $cognome = "$($r.Cognome)".Trim(); $reparto = "$($r.Reparto)".Trim()

    if (-not $nome -or -not $cognome -or $reparto -notin $reparti) {
        Write-Warning "Riga non valida, saltata: $($r | ConvertTo-Csv -NoTypeInformation | Select-Object -Last 1)"
        $errori++; continue
    }

    $sam = ConvertTo-NomeAccount $nome $cognome
    if (Get-ADUser -Filter "SamAccountName -eq '$sam'") {
        Write-Host "Esiste gia': $sam" -ForegroundColor Yellow
        $saltati++; continue
    }

    $ou = "OU=$reparto,$baseUtenti"
    if ($PSCmdlet.ShouldProcess("$sam in $ou", 'Crea utente')) {
        try {
            New-ADUser -Name "$nome $cognome" -GivenName $nome -Surname $cognome `
                -DisplayName "$nome $cognome" -SamAccountName $sam `
                -UserPrincipalName "$sam@$($dominio.DNSRoot)" `
                -Department $reparto -Title $r.Ruolo -Path $ou `
                -AccountPassword $password -ChangePasswordAtLogon $true -Enabled $true `
                -ErrorAction Stop
            Add-ADGroupMember -Identity "GG_$reparto" -Members $sam -ErrorAction Stop
            Write-Host "Creato: $sam ($reparto)" -ForegroundColor Green
            $creati++
        } catch {
            Write-Warning "Errore su ${sam}: $($_.Exception.Message)"
            $errori++
        }
    }
}

Write-Host "`nCreati: $creati  Gia' esistenti: $saltati  Errori: $errori"
