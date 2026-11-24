param(
  [string]$Repo = "miguel-jaeger/pulseclass",
  [string]$SecretName = "INSFORGE_USER_API_KEY"
)

$secure = Read-Host "Pega la user API key de InsForge (empieza con uak_)" -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
  $key = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}

if ([string]::IsNullOrWhiteSpace($key) -or -not $key.StartsWith("uak_")) {
  Write-Error "La clave debe empezar con uak_. Créala en https://insforge.dev/dashboard/settings/api-keys"
  exit 1
}

$key | gh secret set $SecretName --repo $Repo
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ""
gh secret list --repo $Repo
Write-Host ""
Write-Host "Secreto $SecretName configurado en $Repo."
Write-Host "Ejecuta una prueba con: gh workflow run daily-db-backup.yml --repo $Repo"
