function Connect-MgGraph { param($Scopes, $ContextScope, [switch]$NoWelcome) $global:Scopes = $Scopes }
function Get-MgContext { @{ TenantId = 'mine' } }
function Disconnect-MgGraph { $global:Closed = $true }
function Invoke-MgGraphRequest {
	param($Method, $Uri, $OutputType)
	if ($Method -ne 'GET') { throw "The script tried to $Method" }
	$global:Calls += @($Uri)
	$Reply = switch -Regex ($Uri) {
		'servicePrincipals\?\$select' { @{ value = @(
			@{ id = 'a1'; displayName = 'Backup Tool'; accountEnabled = $true; appOwnerOrganizationId = 'x'; verifiedPublisher = @{ displayName = 'Backup Co' } }
			@{ id = 'a2'; displayName = '=HYPERLINK("http://bad.example")'; accountEnabled = $true; appOwnerOrganizationId = 'y'; verifiedPublisher = @{ displayName = $null } }
			@{ id = 'a3'; displayName = 'Our Mailer'; accountEnabled = $false; appOwnerOrganizationId = 'mine'; verifiedPublisher = $null }
			); '@odata.nextLink' = 'page2' } }
		'^page2$' { @{ value = @(
			@{ id = 'a4'; displayName = "Office$([char]27)[31m Thing"; accountEnabled = $true; appOwnerOrganizationId = 'f8cdef31-a31e-4b4a-93e4-5f571e91255a' }
			@{ id = 'a5'; displayName = 'Calendar Only'; accountEnabled = $true; appOwnerOrganizationId = 'z' }) } }
		'/users' { @{ value = @(@{ id = 'u1'; userPrincipalName = 'ann@example.com' }, @{ id = 'u2'; userPrincipalName = 'bob@example.com' }) } }
		"filter=appId eq '00000003" { @{ value = @(@{ id = 'graph'; appRoles = @(@{ id = 'r1'; value = 'Mail.ReadWrite' }, @{ id = 'r2'; value = 'Mail.Send' }, @{ id = 'r3'; value = 'Calendars.Read' }) }) } }
		"filter=appId eq '00000002" { @{ value = @(@{ id = 'exo'; appRoles = @(@{ id = 'r9'; value = 'full_access_as_app' }) }) } }
		'graph/appRoleAssignedTo' { @{ value = @(@{ principalId = 'a1'; appRoleId = 'r1' }, @{ principalId = 'a3'; appRoleId = 'r2' }, @{ principalId = 'a5'; appRoleId = 'r3' }) } }
		'exo/appRoleAssignedTo' { @{ value = @(@{ principalId = 'a1'; appRoleId = 'r9' }) } }
		'oauth2PermissionGrants' { @{ value = @(
			@{ clientId = 'a2'; consentType = 'Principal'; principalId = 'u1'; resourceId = 'graph'; scope = ' openid Mail.Read offline_access' }
			@{ clientId = 'a2'; consentType = 'Principal'; principalId = 'u2'; resourceId = 'graph'; scope = 'Mail.Read MailboxSettings.ReadWrite' }
			@{ clientId = 'a2'; consentType = 'Principal'; principalId = 'gone'; resourceId = 'graph'; scope = 'Mail.ReadBasic' }
			@{ clientId = 'a4'; consentType = 'AllPrincipals'; principalId = $null; resourceId = 'graph'; scope = 'Mail.Read.Shared User.Read' }
			@{ clientId = 'a5'; consentType = 'AllPrincipals'; principalId = $null; resourceId = 'other'; scope = 'Mail.Read' }) } }
		default { throw "Unexpected request: $Uri" }
	}
	$Reply | ConvertTo-Json -Depth 6 | ConvertFrom-Json
}
