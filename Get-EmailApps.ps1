#Requires -Version 5.1
#Requires -Modules Microsoft.Graph.Authentication

<#
.SYNOPSIS
Shows which apps can read or send email in your Microsoft 365.

.DESCRIPTION
It only looks. It asks Microsoft for one permission, Directory.Read.All, and never opens a mailbox.

.EXAMPLE
.\Get-EmailApps.ps1

.EXAMPLE
.\Get-EmailApps.ps1 -HideMicrosoft -CsvPath .\email-apps.csv
#>
param(
	[string]$CsvPath,
	[switch]$HideMicrosoft
)

$ErrorActionPreference = 'Stop'

# Microsoft Graph and Exchange Online. Every permission to a mailbox comes from one of these two.
$MailApis = '00000003-0000-0000-c000-000000000000', '00000002-0000-0ff1-ce00-000000000000'
$MicrosoftTenants = 'f8cdef31-a31e-4b4a-93e4-5f571e91255a', '72f988bf-86f1-41af-91ab-2d7cd011db47'

function Get-Graph {
	param($Url)
	while ($Url) {
		$Page = Invoke-MgGraphRequest -Method GET -Uri $Url -OutputType PSObject
		$Page.value
		$Url = $Page.'@odata.nextLink'
	}
}

function Get-Ability {
	param($Permission)
	switch -Regex ($Permission) {
		'^Mail\.ReadBasic' { 'See senders and subjects'; break }
		'^Mail(-Advanced)?\.ReadWrite|^IMAP\.|^POP\.' { 'Read and delete'; break }
		'^Mail\.Read' { 'Read'; break }
		'^EWS\.|^full_access_as_app$' { 'Full access'; break }
		'^Mail\.Send|^SMTP\.' { 'Send'; break }
		'^MailboxSettings\.ReadWrite' { 'Change inbox rules'; break }
	}
}

# Anybody can name an app anything. This drops hidden characters and stops Excel from running a name as a formula.
function Get-SafeName {
	param($Name)
	$Name = "$Name" -replace '\p{C}', ''
	if ($Name -match '^\s*[=+\-@]') { "'$Name" } else { $Name }
}

function Get-Publisher {
	param($App)
	if ($App.appOwnerOrganizationId -in $MicrosoftTenants) { 'Microsoft' }
	elseif ($App.appOwnerOrganizationId -eq $TenantId) { 'Your company' }
	elseif ($App.verifiedPublisher.displayName) { "$(Get-SafeName $App.verifiedPublisher.displayName) (verified)" }
	else { 'Not verified' }
}

Connect-MgGraph -Scopes 'Directory.Read.All' -ContextScope Process -NoWelcome
try {
	$TenantId = (Get-MgContext).TenantId

	$Apps = @{}
	Get-Graph 'v1.0/servicePrincipals?$select=id,displayName,accountEnabled,appOwnerOrganizationId,verifiedPublisher&$top=999' |
		ForEach-Object { $Apps[$_.id] = $_ }

	$Users = @{}
	Get-Graph 'v1.0/users?$select=id,userPrincipalName&$top=999' | ForEach-Object { $Users[$_.id] = $_.userPrincipalName }

	$ApiIds = @()
	$Access = @(
		foreach ($AppId in $MailApis) {
			$Api = Get-Graph "v1.0/servicePrincipals?`$filter=appId eq '$AppId'&`$select=id,appRoles"
			if (!$Api) { continue }
			$ApiIds += $Api.id
			$RoleNames = @{}
			$Api.appRoles | ForEach-Object { $RoleNames[$_.id] = $_.value }

			Get-Graph "v1.0/servicePrincipals/$($Api.id)/appRoleAssignedTo?`$top=999" | ForEach-Object {
				[pscustomobject]@{ AppId = $_.principalId; Permission = $RoleNames[$_.appRoleId]; Order = 0; Mailbox = 'Every mailbox' }
			}
		}

		Get-Graph 'v1.0/oauth2PermissionGrants?$top=999' | Where-Object { $_.resourceId -in $ApiIds } | ForEach-Object {
			$Grant = $_
			$Everybody = $Grant.consentType -eq 'AllPrincipals'
			$Mailbox = if ($Everybody) { 'Anybody who signs in to it' } elseif ($Users[$Grant.principalId]) { $Users[$Grant.principalId] } else { 'A deleted user' }
			-split $Grant.scope | ForEach-Object {
				[pscustomobject]@{ AppId = $Grant.clientId; Permission = $_; Order = if ($Everybody) { 1 } else { 2 }; Mailbox = $Mailbox }
			}
		}
	) | Where-Object { Get-Ability $_.Permission }
}
finally {
	Disconnect-MgGraph | Out-Null
}

$Report = $Access | Group-Object AppId, Order | ForEach-Object {
	$App = $Apps[$_.Group[0].AppId]
	[pscustomobject]@{
		App = Get-SafeName $App.displayName
		MadeBy = Get-Publisher $App
		Can = ($_.Group.Permission | ForEach-Object { Get-Ability $_ } | Sort-Object -Unique) -join ', '
		Mailboxes = ($_.Group.Mailbox | Sort-Object -Unique) -join ', '
		TurnedOn = [bool]$App.accountEnabled
		Permissions = ($_.Group.Permission | Sort-Object -Unique) -join ', '
		Order = $_.Group[0].Order
	}
} | Where-Object { !$HideMicrosoft -or $_.MadeBy -ne 'Microsoft' } |
	Sort-Object @{ e = { $_.MadeBy -eq 'Microsoft' } }, Order, App

if (!$Report) {
	Write-Output "No apps can get to your email that way."
	return
}

$Everywhere = @($Report | Where-Object { $_.Order -eq 0 -and $_.TurnedOn -and $_.MadeBy -ne 'Microsoft' })
$AppCount = @($Report.App | Sort-Object -Unique).Count
Write-Output "$AppCount app(s) can get to email here. $($Everywhere.Count) of them can do it in every mailbox, not counting Microsoft's own or any that are turned off."

$Report | Format-List @{ n = 'App'; e = { if ($_.TurnedOn) { $_.App } else { "$($_.App) (turned off)" } } }, MadeBy, Can, Mailboxes

if ($CsvPath) {
	# 5.1 writes an extra line at the top unless you tell it not to. Newer versions warn if you do.
	$NoHeader = if ($PSVersionTable.PSVersion.Major -lt 6) { @{ NoTypeInformation = $true } } else { @{} }
	$Report | Select-Object * -ExcludeProperty Order | Export-Csv -Path $CsvPath -Encoding UTF8 @NoHeader
	Write-Output "Saved to $CsvPath"
}
