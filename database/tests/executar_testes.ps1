
# ============================================================
# MesaSync Database
# Executor automatizado dos testes
#
# Executa os arquivos SQL na ordem numerica e apresenta
# um resumo dos resultados.
# Restrito ao banco local de desenvolvimento.
# ============================================================

$ErrorActionPreference = "Stop"

$DbHost = "localhost"
$DbPort = "5432"
$DbName = "mesasync_dev"
$DbUser = "mesasync_migrator"

if (-not (Get-Command psql -ErrorAction SilentlyContinue)) {
    throw "PostgreSQL CLI (psql) nao encontrado."
}

$Arquivos = @(
    Get-ChildItem -Path $PSScriptRoot -Filter "*.sql" -File |
        Sort-Object Name
)

$Aprovados = 0
$Reprovados = 0
$Pendentes = 0

$SenhaAnterior = $env:PGPASSWORD

$Credencial = Get-Credential `
    -UserName $DbUser `
    -Message "Informe a senha do banco local MesaSync"

if ($null -eq $Credencial) {
    throw "Credencial nao informada."
}

try {

    $env:PGPASSWORD = $Credencial.GetNetworkCredential().Password

    Write-Host ""
    Write-Host "====================================" -ForegroundColor Cyan
    Write-Host " MESASYNC - TESTES DO BANCO DE DADOS" -ForegroundColor Cyan
    Write-Host "====================================" -ForegroundColor Cyan

    foreach ($Arquivo in $Arquivos) {

        if ($Arquivo.Length -eq 0) {

            Write-Host "[PENDENTE] $($Arquivo.Name)" -ForegroundColor Yellow

            $Pendentes++
            continue
        }

        Write-Host ""
        Write-Host "Executando: $($Arquivo.Name)" -ForegroundColor Cyan

        & psql `
            -X `
            -w `
            -h $DbHost `
            -p $DbPort `
            -U $DbUser `
            -d $DbName `
            -v ON_ERROR_STOP=1 `
            -f $Arquivo.FullName

        if ($LASTEXITCODE -eq 0) {

            Write-Host "[APROVADO] $($Arquivo.Name)" -ForegroundColor Green

            $Aprovados++

        }
        else {

            Write-Host "[REPROVADO] $($Arquivo.Name)" -ForegroundColor Red

            $Reprovados++
        }
    }

}
finally {

    if ($null -eq $SenhaAnterior) {

        Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue

    }
    else {

        $env:PGPASSWORD = $SenhaAnterior

    }

    Remove-Variable Credencial -ErrorAction SilentlyContinue
    Remove-Variable SenhaAnterior -ErrorAction SilentlyContinue

}

Write-Host ""
Write-Host "===================================="
Write-Host " RESULTADO FINAL"
Write-Host "===================================="

Write-Host "Aprovados:  $Aprovados" -ForegroundColor Green
Write-Host "Reprovados: $Reprovados" -ForegroundColor Red
Write-Host "Pendentes:  $Pendentes" -ForegroundColor Yellow

if ($Reprovados -gt 0) {

    Write-Host "Existem testes com falhas." -ForegroundColor Red
    exit 1

}

if ($Pendentes -gt 0 -or $Aprovados -eq 0) {

    Write-Host "Suite de testes incompleta." -ForegroundColor Yellow
    exit 2

}

Write-Host "Todos os testes foram aprovados." -ForegroundColor Green

exit 0
