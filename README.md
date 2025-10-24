# **🚧 Soma de Minkowski (C-Obstáculo) e Planejamento de Movimento em Godot 4.x**

Repositório dedicado à visualização e análise de desempenho do algoritmo de **Soma de Minkowski por Convolução (**$O(N+M)$**)**, utilizado para calcular o C-Obstáculo no contexto de planejamento de movimento para translações.

O projeto permite a interação em tempo real com polígonos convexos (Obstáculos $O$ e Robôs $R$) e gera o C-Obstáculo (espaço de configurações proibidas, $C\_{obst} \= O \\oplus (-R)$).

## **✨ Recursos e Interação**

O projeto é executado como uma cena 2D interativa onde o usuário pode definir os polígonos de entrada e acionar o cálculo do C-Obstáculo.

| Botão / Evento | Ação |
| :---- | :---- |
| **Clique Esquerdo** | Adiciona um novo ponto para o polígono em construção. |
| **Clique Direito** | Remove o último ponto adicionado. |
| **Add Obstáculo** | Seleciona o modo de desenho para Obstáculos (**Vermelho**). |
| **Add Robô** | Seleciona o modo de desenho para o Robô (**Azul**). |
| **Fechar Polígono** | Finaliza o desenho do polígono atual e aplica o **Convex Hull**. |
| **Calcular Minkowski** | Executa o cálculo da Soma de Minkowski para todos os pares (Obstáculo $\\oplus$ Robô), gerando os C-Obstáculos (**Verde**). |
| **Exportar CSV/JSON** | Salva métricas de desempenho e dados dos polígonos em arquivos no diretório user://. |

## **📐 Conceito Central: O C-Obstáculo**

No Planejamento de Movimento (Motion Planning), o espaço de configurações proibidas ($C\_{obst}$) é o conjunto de todas as posições do robô onde ele colidiria com um obstáculo.

Para um robô $R$ que só pode **transladar** (mover-se sem girar) e um obstáculo $O$, o $C\_{obst}$ é dado pela Soma de Minkowski de $O$ com a reflexão negada de $R$:

$$C\_{obst} \= O \\oplus (-R)$$  
O robô $R$ é refletido em relação à origem ($(-R)$), centralizado em seu centroide, e então somado ao obstáculo $O$ usando o algoritmo de convolução $O(N+M)$. Se o ponto de referência do robô estiver dentro do $C\_{obst}$ (polígono verde), ocorre uma colisão.

## **📊 Análise de Desempenho e Geração de Dados**

Ao pressionar **Exportar CSV**, o projeto gera dois arquivos no diretório user://:

### **1\. minkowski\_metrics.csv (Métricas de Desempenho)**

Este arquivo é essencial para validar a complexidade $O(N+M)$ do algoritmo. Ele registra o tempo de execução para cada par (Obstáculo, Robô) processado:

| Coluna | Descrição |
| :---- | :---- |
| n\_a\_vertices | Número de vértices do Obstáculo ($N$). |
| n\_b\_vertices | Número de vértices do Robô ($M$). |
| **n\_input\_points** | Soma de vértices de entrada ($N \+ M$). |
| n\_vertices\_output | Número de vértices do C-Obstáculo gerado. |
| **time\_ms** | Tempo de execução (ms) do algoritmo de convolução. |

### **2\. minkowski\_data.json (Dados Geométricos Detalhados)**

Este arquivo JSON contém a representação completa de todos os polígonos na tela, além de uma tabela de distância mínima entre os polígonos de entrada.

| Campo | Descrição |
| :---- | :---- |
| polygons | Array com a lista de todos os polígonos (entrada e C-Obstáculos) com seus vértices. |
| **pairwise\_min\_distances** | Distância euclidiana mínima calculada entre todos os pares Obstáculo/Robô. **Nota:** Se a distância for zero, os polígonos de entrada estão se tocando ou se sobrepondo. |

## **⚙️ Como Rodar o Projeto**

1. **Pré-requisito:** Instale a Godot Engine 4.x (o projeto foi desenvolvido na versão 4.5).  
2. **Clone o Repositório:** (Insira o link do seu repositório aqui)  
3. **Abra na Godot:** Importe a pasta clonada como um projeto na Godot Engine.  
4. **Execute:** Execute a cena principal (pressione F5).  
5. **Análise:** Após gerar alguns C-Obstáculos, pressione "Exportar CSV" e use os dados gerados (em user://) para plotar o crescimento de time\_ms vs. n\_input\_points e validar a complexidade linear $O(N+M)$.