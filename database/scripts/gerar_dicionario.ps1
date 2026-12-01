
# ============================================================
# MesaSync Database
# Gerador automatizado do dicionario de dados
#
# Extrai os metadados do banco local e gera a documentacao
# Markdown sem armazenar credenciais no repositorio.
# ============================================================

$ErrorActionPreference = "Stop"

# Configuracoes do ambiente local.

$DbHost = "localhost"
$DbPort = "5432"
$DbName = "mesasync_dev"
$DbUser = "mesasync_migrator"

# Identifica os diretorios do projeto.

$DatabaseDir = Split-Path $PSScriptRoot -Parent
$DocsDir = Join-Path $DatabaseDir "docs"

$SqlFile = Join-Path $PSScriptRoot "gerar_dicionario.sql"

$OutputFile = Join-Path $DocsDir "dicionario_dados.md"

$TempFile = Join-Path $DocsDir (
    "dicionario_" + [guid]::NewGuid().ToString("N") + ".tmp"
)

# Verifica os pre-requisitos.

if (-not (Get-Command psql -ErrorAction SilentlyContinue)) {
    throw "PostgreSQL CLI (psql) nao encontrado."
}

if (-not (Test-Path $SqlFile)) {
    throw "Script SQL nao encontrado: $SqlFile"
}

if (-not (Test-Path $DocsDir)) {
    New-Item `
        -ItemType Directory `
        -Path $DocsDir `
        -Force | Out-Null
}

Write-Host ""
Write-Host "====================================" -ForegroundColor Cyan
Write-Host " MESASYNC - DICIONARIO DE DADOS" -ForegroundColor Cyan
Write-Host "====================================" -ForegroundColor Cyan

Write-Host ""
Write-Host "Banco: $DbName"
Write-Host "Schema: mesasync"
Write-Host ""

# Preserva as configuracoes anteriores da sessao.

$CodificacaoAnterior = $env:PGCLIENTENCODING

try {

    $env:PGCLIENTENCODING = "UTF8"

    Write-Host "Extraindo metadados..." -ForegroundColor Cyan

    # A senha sera solicitada pelo proprio psql.
    # A saida e gravada primeiro em um arquivo temporario.

    & psql `
        -X `
        -q `
        -A `
        -t `
        -W `
        -h $DbHost `
        -p $DbPort `
        -U $DbUser `
        -d $DbName `
        -v ON_ERROR_STOP=1 `
        -f $SqlFile `
        -o $TempFile

    if ($LASTEXITCODE -ne 0) {
        throw "Falha durante a extracao dos metadados."
    }

    if (-not (Test-Path $TempFile)) {
        throw "Arquivo temporario nao gerado."
    }

    if ((Get-Item $TempFile).Length -eq 0) {
        throw "O dicionario gerado esta vazio."
    }

    $Conteudo = Get-Content `
        -LiteralPath $TempFile `
        -Raw `
        -Encoding UTF8

    # Verifica a presenca das principais secoes.

    $SecoesEsperadas = @(
        "Tabelas do sistema",
        "Relacionamentos entre tabelas",
        "Views operacionais",
        "Manuten"
    )

    foreach ($Secao in $SecoesEsperadas) {

        if (-not $Conteudo.Contains($Secao)) {
            throw "Secao esperada nao encontrada: $Secao"
        }

    }

    # Substitui a documentacao somente apos a validacao.

    Move-Item `
        -LiteralPath $TempFile `
        -Destination $OutputFile `
        -Force

    $Arquivo = Get-Item $OutputFile

    Write-Host ""
    Write-Host "Dicionario gerado com sucesso!" -ForegroundColor Green

    Write-Host ""
    Write-Host "Arquivo: $($Arquivo.FullName)"

    Write-Host (
        "Tamanho: {0:N2} KB" -f ($Arquivo.Length / 1KB)
    )

}
finally {

    # Remove arquivos temporarios remanescentes.

    if (Test-Path $TempFile) {

        Remove-Item `
            -LiteralPath $TempFile `
            -Force

    }

    # Restaura a configuracao original da sessao.

    if ($null -eq $CodificacaoAnterior) {

        Remove-Item `
            Env:PGCLIENTENCODING `
            -ErrorAction SilentlyContinue

    }
    else {

        $env:PGCLIENTENCODING = $CodificacaoAnterior

    }

}
