# Guia de contribuição

[English](CONTRIBUTING.md) | Português

Contribuições, sugestões, relatos de problemas e discussões
técnicas são bem-vindos.

## Fluxo de desenvolvimento

A branch main é protegida e representa o estado validado
do projeto.

Todas as alterações devem ser desenvolvidas em branches
independentes e integradas por meio de pull requests.

### Nomenclatura das branches

Utilize nomes descritivos:

- `feature/` - Novas funcionalidades.
- `fix/` - Correções de problemas.
- `refactor/` - Melhorias internas.
- `docs/` - Documentação.
- `test/` - Testes automatizados.
- `ci/` - Integração contínua.
- `chore/` - Manutenção.

## Validação local

Execute a validação automatizada antes de enviar alterações:

    python3 tools/ci/run_tests.py

A interface de compatibilidade com Bash também está disponível:

    bash tools/ci/run_tests.sh

A validação inclui:

- Importação do projeto.
- Descoberta automática das suítes de testes.
- Execução dos testes automatizados.
- Inicialização do projeto em modo headless.
- Detecção de erros e limites de tempo de execução.

## Integração contínua

Todo pull request deve passar pela validação automatizada em:

- Linux.
- Windows.
- macOS.

A infraestrutura de integração contínua verifica a versão
da Godot e a integridade do arquivo baixado por meio de SHA-256.

Os logs de validação são disponibilizados individualmente
para cada plataforma.

## Pull requests

Antes de enviar um pull request:

1. Mantenha as alterações focadas em um objetivo específico.
2. Sincronize sua branch com a main.
3. Execute a validação automatizada localmente.
4. Verifique possíveis conflitos de integração.
5. Descreva as alterações e suas motivações.
6. Registre alterações relevantes no CHANGELOG.md.
7. Resolva todas as discussões da revisão.

Todas as verificações obrigatórias devem ser aprovadas
antes da integração.

## Diretrizes de código

- Utilize inglês nos nomes de arquivos, identificadores e comentários.
- Mantenha os textos apresentados ao jogador em português.
- Respeite a arquitetura existente do projeto.
- Evite alterações que não estejam relacionadas à proposta.
- Preserve as funcionalidades existentes.
- Adicione testes automatizados para novos comportamentos.
- Não envie credenciais, segredos ou arquivos gerados automaticamente.

## Proteção da branch main

Envios diretos para a main são restritos.

Force pushes e exclusão da branch principal são proibidos.

As regras de proteção se aplicam a todos os colaboradores,
incluindo os administradores do repositório.

A aprovação humana não é obrigatória neste momento,
mas a validação automatizada é indispensável.

## Mensagens de commit

Utilize mensagens claras, descritivas e em inglês.

Exemplos:

    feat: implement new navigation system
    fix: resolve drone recovery issue
    test: expand mission validation
    docs: update contribution guidelines
    ci: improve automated validation

## Relatando problemas

Ao relatar um problema, inclua informações relevantes:

- Sistema operacional.
- Versão da Godot.
- Etapas para reproduzir o problema.
- Comportamento esperado.
- Comportamento observado.
- Logs ou capturas de tela relevantes.

Mantenha as discussões construtivas e focadas na melhoria
do projeto.
