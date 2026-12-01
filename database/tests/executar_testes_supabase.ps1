
# ============================================================
# MesaSync Database
# Executor de testes - Ambiente Supabase
#
# Responsabilidade:
# Executar a suite de testes no PostgreSQL remoto,
# preservando o executor do ambiente local.
# ============================================================

$ErrorActionPreference = "Stop"

# Configuracao do ambiente remoto.

$DbHost = "aws-1-us-east-2.pooler.supabase.com"
$DbPort = "5432"
$DbName = "postgres"
$DbUser = "postgres.eujnfvkvngqsysgqwkms"

$TestsDir = $PSScriptRoot

$Aprovados = 0
$Reprovados = 0
$Pendentes = 0

$ArquivosReprovados = @()

# Verifica a disponibilidade do PostgreSQL CLI.

if (-not (Get-Command psql -ErrorAction SilentlyContinue)) {
    throw "PostgreSQL CLI (psql) nao encontrado."
}

Write-Host ""
Write-Host "====================================" -ForegroundColor Cyan
Write-Host " MESASYNC - TESTES NO SUPABASE" -ForegroundColor Cyan
Write-Host "====================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "Host: $DbHost"
Write-Host "Banco: $DbName"
Write-Host "Schema: mesasync"
Write-Host "Ambiente: REMOTO"
Write-Host ""

Write-Host "Execute somente em ambiente de desenvolvimento." -ForegroundColor Yellow
Write-Host "Nao execute durante operacoes de outros servicos." -ForegroundColor Yellow

$Confirmacao = Read-Host "Digite SUPABASE para confirmar"

if ($Confirmacao -cne "SUPABASE") {
    Write-Host "Execucao cancelada." -ForegroundColor Yellow
    exit 2
}

# Solicita a senha sem registra-la no codigo.

$Credencial = Get-Credential `
    -UserName $DbUser `
    -Message "Informe a senha do banco Supabase"

# Preserva as variaveis anteriores.

$SenhaAnterior = $env:PGPASSWORD
$SSLAnterior = $env:PGSSLMODE
$EncodingAnterior = $env:PGCLIENTENCODING
$TimeoutAnterior = $env:PGCONNECT_TIMEOUT

try {

    $env:PGPASSWORD = $Credencial.GetNetworkCredential().Password
    $env:PGSSLMODE = "require"
    $env:PGCLIENTENCODING = "UTF8"
    $env:PGCONNECT_TIMEOUT = "15"

    Remove-Variable Credencial

    # Valida a conexao antes de executar os testes.

    Write-Host ""
    Write-Host "Validando conexao remota..." -ForegroundColor Cyan

    & psql `
        -X `
        -w `
        -h $DbHost `
        -p $DbPort `
        -U $DbUser `
        -d $DbName `
        -v ON_ERROR_STOP=1 `
        -c "SELECT current_database(), current_user, current_setting('server_version');"

    if ($LASTEXITCODE -ne 0) {
        throw "Nao foi possivel conectar ao Supabase."
    }

    # Localiza os arquivos SQL da suite.

    $Arquivos = @(
        Get-ChildItem `
            -LiteralPath $TestsDir `
            -Filter "*.sql" `
            -File |
        Sort-Object Name
    )

    if ($Arquivos.Count -ne 9) {
        throw "Esperados 9 arquivos SQL. Encontrados: $($Arquivos.Count)"
    }

    # Executa cada arquivo separadamente.

    foreach ($Arquivo in $Arquivos) {

        Write-Host ""
        Write-Host "------------------------------------"
        Write-Host "Executando: $($Arquivo.Name)" -ForegroundColor Cyan
        Write-Host "------------------------------------"

        if ($Arquivo.Length -eq 0) {

            $Pendentes++

            Write-Host "[PENDENTE] $($Arquivo.Name)" -ForegroundColor Yellow

            continue
        }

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

            $Aprovados++

            Write-Host "[APROVADO] $($Arquivo.Name)" -ForegroundColor Green

        }
        else {

            $Reprovados++

            $ArquivosReprovados += $Arquivo.Name

            Write-Host "[REPROVADO] $($Arquivo.Name)" -ForegroundColor Red

        }
    }

    # Apresenta o resultado consolidado.

    Write-Host ""
    Write-Host "====================================" -ForegroundColor Cyan
    Write-Host " RESULTADO FINAL - SUPABASE" -ForegroundColor Cyan
    Write-Host "====================================" -ForegroundColor Cyan

    Write-Host "Aprovados:  $Aprovados" -ForegroundColor Green
    Write-Host "Reprovados: $Reprovados" -ForegroundColor Red
    Write-Host "Pendentes:  $Pendentes" -ForegroundColor Yellow

    if ($Reprovados -gt 0) {

        Write-Host ""
        Write-Host "Arquivos reprovados:" -ForegroundColor Red

        foreach ($Nome in $ArquivosReprovados) {
            Write-Host " - $Nome"
        }

        exit 1
    }

    if ($Pendentes -gt 0) {

        Write-Host "Existem testes pendentes." -ForegroundColor Yellow
        exit 2
    }

    Write-Host ""
    Write-Host "Todos os testes remotos foram aprovados." -ForegroundColor Green

    exit 0

}
finally {

    # Restaura as configuracoes anteriores da sessao.

    $env:PGPASSWORD = $SenhaAnterior
    $env:PGSSLMODE = $SSLAnterior
    $env:PGCLIENTENCODING = $EncodingAnterior
    $env:PGCONNECT_TIMEOUT = $TimeoutAnterior

}
