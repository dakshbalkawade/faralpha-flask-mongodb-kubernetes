$ErrorActionPreference = 'Stop'

function Convert-SecureToPlainText([Security.SecureString]$SecureValue) {
    $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureValue)
    try {
        return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
    }
}

Write-Host 'Create credentials for the local MongoDB Kubernetes lab.' -ForegroundColor Cyan
Write-Host 'Use long passwords. Avoid reusing a personal password.'
$rootSecure = Read-Host 'MongoDB root password' -AsSecureString
$appSecure = Read-Host 'Flask application database password' -AsSecureString
$rootPassword = Convert-SecureToPlainText $rootSecure
$appPassword = Convert-SecureToPlainText $appSecure

if ($rootPassword -notmatch '^[A-Za-z0-9]{16,}$' -or $appPassword -notmatch '^[A-Za-z0-9]{16,}$') {
    throw 'Both passwords must be at least 16 characters and use letters and digits only.'
}

$secretYaml = & kubectl create secret generic mongodb-auth `
    --namespace flask-mongodb `
    --from-literal=MONGO_INITDB_ROOT_USERNAME=mongoadmin `
    "--from-literal=MONGO_INITDB_ROOT_PASSWORD=$rootPassword" `
    --from-literal=MONGO_APP_USERNAME=flaskapp `
    "--from-literal=MONGO_APP_PASSWORD=$appPassword" `
    --dry-run=client -o yaml
if ($LASTEXITCODE -ne 0) { throw 'kubectl could not generate the Secret manifest.' }
$secretYaml | & kubectl apply -f -
if ($LASTEXITCODE -ne 0) { throw 'Could not apply mongodb-auth Secret.' }
Write-Host 'Kubernetes Secret mongodb-auth created/updated.' -ForegroundColor Green
$rootPassword = $null
$appPassword = $null
