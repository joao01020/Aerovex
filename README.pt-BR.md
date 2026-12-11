# Jogo de Tecnologia em Mundo Aberto

[![Continuous Integration](https://github.com/joao01020/Aerovex/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/joao01020/Aerovex/actions/workflows/ci.yml)

[English](README.md) | **Português (Brasil)**

[Histórico de alterações](CHANGELOG.md)

> Um jogo experimental em primeira pessoa focado em tecnologia,
> exploração, drones e operações simuladas de cibersegurança.

## Sobre o projeto

Um jogo independente desenvolvido com Godot Engine, explorando
a interação entre ambientes físicos e digitais dentro de um
mundo aberto.

O projeto combina operações com drones, sistemas computacionais,
redes virtuais, eletrônica e missões interativas em uma
experiência de jogo interconectada.

Em vez de tratar a tecnologia como um elemento decorativo,
o projeto explora a tecnologia como uma mecânica central
do jogo.

## Funcionalidades atuais

### Mundo e exploração

- Exploração em primeira pessoa.
- Ambiente urbano gerado proceduralmente.
- Edifícios e ambientes interativos.
- Sistema de progressão das noites.
- Navegação e marcadores de missão.
- Inventário e equipamentos interativos.

### Sistemas de drones

- Simulação de voo baseada em física.
- Controle remoto de voo.
- Telemetria de voo.
- Posicionamento e recolhimento de drones.
- Sistemas de colisão física e danos.
- Terminal remoto e programas instalados.
- Armazenamento interno e transferência virtual de arquivos.

### Computador virtual

- Ambiente de trabalho interativo.
- Sistema de arquivos virtual.
- Gerenciador de arquivos e terminal.
- Navegador virtual.
- Gerenciamento de dispositivos USB.
- Mensagens e notificações.
- Aplicativos de contratos e finanças.

### Redes e cibersegurança

- Redes sem fio simuladas.
- Roteadores e servidores virtuais.
- Intensidade e cobertura de sinal.
- Serviços web virtuais.
- Autenticação e gerenciamento de sessões.
- Descoberta simulada de credenciais.
- Monitoramento remoto de redes.

### Vigilância

- Câmeras físicas de segurança.
- Alcances de detecção e campos de visão individuais.
- Exposição independente do jogador e do drone.
- Verificação de obstáculos na linha de visão.
- Incidentes de segurança.
- Gravações virtuais de vigilância.
- Download e exclusão de gravações.
- Suspensão e retomada de missões.

### Missões e progressão

- Contratos interativos.
- Objetivos sequenciais de missão.
- Orientação dinâmica durante as missões.
- Recompensas financeiras.
- Objetivos de recuperação de incidentes.
- Tutoriais interativos.

## Arquitetura

O projeto segue uma arquitetura modular, separando
as mecânicas de jogo, simulação, apresentação e
sistemas especializados.

| Diretório | Responsabilidade |
| --- | --- |
| assets/ | Recursos visuais |
| scenes/ | Cenas e composição do mundo |
| scripts/aircraft/ | Componentes de aeronaves |
| scripts/flight/ | Mecânicas de voo |
| scripts/computer/ | Ambiente computacional virtual |
| scripts/electronics/ | Componentes eletrônicos |
| scripts/environment/ | Geração de ambientes |
| scripts/finance/ | Sistemas financeiros |
| scripts/hacking/ | Operações simuladas de cibersegurança |
| scripts/interaction/ | Interação com o mundo |
| scripts/inventory/ | Gerenciamento de equipamentos |
| scripts/missions/ | Contratos e progressão de missões |
| scripts/navigation/ | Mapas e navegação |
| scripts/network/ | Infraestrutura de redes virtuais |
| scripts/notifications/ | Sistemas de notificações |
| scripts/storage/ | Armazenamento e transferência de arquivos |
| scripts/surveillance/ | Detecção e incidentes de segurança |
| scripts/telemetry/ | Telemetria de voo |
| scripts/tutorial/ | Aprendizado e orientação interativa |
| scripts/ui/ | Interfaces de usuário |
| scripts/world/ | Estado e progressão do mundo |
| hardware/ | Desenvolvimento relacionado a hardware |
| shaders/ | Shaders de renderização |
| tests/ | Testes automatizados |
| docs/ | Documentação do projeto |

## Tecnologias

- Godot Engine 4.7.2
- GDScript
- Física 3D da Godot
- Git
- Ambiente de desenvolvimento Linux

## Como começar

### Requisitos

- Godot Engine 4.7.2
- Git

### Executando o projeto

Clone o repositório:

    git clone https://github.com/joao01020/Aerovex.git
    cd Aerovex

Abra o projeto no editor da Godot:

    godot --editor --path .

Execute o jogo:

    godot --path .

## Testes automatizados

O projeto inclui testes automatizados que abrangem
seus principais sistemas e serviços de gameplay.

Resultados da última regressão:

- Suítes de testes: 43
- Suítes com falhas: 0
- Falhas de testes reportadas: 0
- Código de saída da validação: 0

Execute todas as suítes de testes:

    while IFS= read -r test; do
        godot --headless --path . --script "$test" || exit 1
    done < <(find tests -type f -name 'test_*.gd' | sort)

## Estado do desenvolvimento

O projeto está em desenvolvimento experimental ativo.

Os sistemas principais são implementados, testados
e integrados de maneira incremental. As mecânicas de
jogo, interfaces e o design do mundo podem mudar
ao longo do desenvolvimento.

Os resultados dos testes automatizados não substituem
a validação manual do gameplay.

## Aviso sobre a simulação

Todas as operações de cibersegurança, credenciais,
redes, servidores e gravações de vigilância são
simuladas dentro do ambiente do jogo.

O projeto não realiza ataques contra redes reais
ou sistemas computacionais externos.

---

Desenvolvimento independente. Criado com Godot.
