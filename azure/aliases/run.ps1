using namespace System.Net

param($Request, $TriggerMetadata)

$ErrorActionPreference = 'Stop'

function Send-Json($StatusCode, $Body) {
    Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
        StatusCode = $StatusCode
        Headers    = @{ 'Content-Type' = 'application/json' }
        Body       = ConvertTo-Json -InputObject $Body -Compress
    })
}

function ConvertTo-Alias($Group) {
    @{
        Id    = $Group.Guid.ToString()
        Name  = $Group.Name
        Email = $Group.PrimarySmtpAddress
        State = 'ENABLED'
    }
}

$connection = Get-ConnectionInformation | Where-Object { $_.State -eq 'Connected' -and $_.TokenStatus -eq 'Active' }
if (-not $connection) {
    Connect-ExchangeOnline -ManagedIdentity -Organization $env:EXCHANGE_ORGANIZATION -ShowBanner:$false `
        -CommandName Get-DistributionGroup, New-DistributionGroup, Add-RecipientPermission
}

if ($Request.Method -eq 'GET') {
    $aliases = @(Get-DistributionGroup -ResultSize Unlimited | ForEach-Object { ConvertTo-Alias $_ })
    Send-Json ([HttpStatusCode]::OK) $aliases
    return
}

$email = $Request.Body.email
try {
    $group = New-DistributionGroup -Name $Request.Body.aliasName -Alias $email.Split('@')[0] -PrimarySmtpAddress $email `
        -Members $env:MAILBOX -RequireSenderAuthenticationEnabled $false `
        -MemberJoinRestriction Closed -MemberDepartRestriction Closed
    Add-RecipientPermission $email -Trustee $env:MAILBOX -AccessRights SendAs -Confirm:$false | Out-Null
    Send-Json ([HttpStatusCode]::OK) (ConvertTo-Alias $group)
} catch {
    Write-Warning "Create ${email}: $_"
    Send-Json ([HttpStatusCode]::BadRequest) @{ error = @{ message = $_.Exception.Message } }
}
