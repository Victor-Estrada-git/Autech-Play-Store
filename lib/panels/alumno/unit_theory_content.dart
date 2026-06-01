// ─── Modelos ─────────────────────────────────────────────────────────────────

abstract class ContentBlock {
  const ContentBlock();
}

/// Párrafo de texto explicativo
class TextBlock extends ContentBlock {
  final String text;
  const TextBlock(this.text);
}

/// Fórmula o notación matemática destacada
class FormulaBlock extends ContentBlock {
  final String label;
  final String formula;
  const FormulaBlock({this.label = '', required this.formula});
}

/// Caja de ejemplo con ítems etiquetados
class ExampleBlock extends ContentBlock {
  final String? title;
  final List<ExItem> items;
  const ExampleBlock({this.title, required this.items});
}

class ExItem {
  final String label;
  final String value;
  const ExItem(this.label, this.value);
}

/// Definición formal (borde izquierdo destacado)
class DefinitionBlock extends ContentBlock {
  final String text;
  const DefinitionBlock(this.text);
}

/// Lista de viñetas con título opcional
class BulletBlock extends ContentBlock {
  final String? title;
  final List<String> items;
  const BulletBlock({this.title, required this.items});
}

/// Elemento visual pre-definido
class VisualBlock extends ContentBlock {
  final VisualType type;
  final Map<String, dynamic> data;
  const VisualBlock({required this.type, required this.data});
}

enum VisualType { statesDiagram, transitionTable, stringProgress }

/// Una "tarjeta" de la lección de teoría
class TheoryCard {
  final String title;
  final List<ContentBlock> blocks;
  const TheoryCard({required this.title, required this.blocks});
}

// ─── Mapa principal ───────────────────────────────────────────────────────────

final Map<String, List<TheoryCard>> kUnitTheoryContent = {
  // Unidades 1 y 2
  'u0_t0': _u1Topic0,
  'u0_t1': _u1Topic1,
  'u0_t2': _u1Topic2,
  'u0_t3': _u1Topic3,
  'u1_t0': _u2Topic0,
  'u1_t1': _u2Topic1,
  'u1_t2': _u2Topic2,
  'u1_t3': _u2Topic3,
  // Unidades 3–8
  'u2_t0': _u3Topic0,
  'u2_t1': _u3Topic1,
  'u2_t2': _u3Topic2,
  'u2_t3': _u3Topic3,
  'u3_t0': _u4Topic0,
  'u3_t1': _u4Topic1,
  'u3_t2': _u4Topic2,
  'u3_t3': _u4Topic3,
  'u4_t0': _u5Topic0,
  'u4_t1': _u5Topic1,
  'u4_t2': _u5Topic2,
  'u4_t3': _u5Topic3,
  'u5_t0': _u6Topic0,
  'u5_t1': _u6Topic1,
  'u5_t2': _u6Topic2,
  'u5_t3': _u6Topic3,
  'u6_t0': _u7Topic0,
  'u6_t1': _u7Topic1,
  'u6_t2': _u7Topic2,
  'u6_t3': _u7Topic3,
  'u7_t0': _u8Topic0,
  'u7_t1': _u8Topic1,
  'u7_t2': _u8Topic2,
  'u7_t3': _u8Topic3,
};

// ═════════════════════════════════════════════════════════════════════════════
// UNIDAD 1: Cadenas y Lenguajes
// ═════════════════════════════════════════════════════════════════════════════

final _u1Topic0 = <TheoryCard>[
  TheoryCard(
    title: '¿Qué es un Alfabeto?',
    blocks: [
      const TextBlock(
        'En teoría de la computación, un alfabeto (Σ) es un conjunto '
        'finito y no vacío de símbolos. Es el bloque básico con el '
        'que construimos cadenas y lenguajes.',
      ),
      const DefinitionBlock(
        'Un alfabeto Σ es un conjunto finito no vacío de símbolos. '
        'Por ejemplo: Σ = {a, b}, Σ = {0, 1}, Σ = {A–Z}.',
      ),
      const BulletBlock(
        title: 'Ejemplos de alfabetos:',
        items: [
          'Σ = {0, 1}  →  alfabeto binario',
          'Σ = {a, b, c}  →  tres letras minúsculas',
          'Σ = {A, B, …, Z}  →  abecedario latino',
          'Σ = {(, ), +, *, id}  →  tokens de expresiones',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Cadenas y su Longitud',
    blocks: [
      const TextBlock(
        'Una cadena (o palabra) es una secuencia finita de símbolos '
        'tomados de un alfabeto Σ. La longitud de una cadena w se '
        'denota |w| y cuenta el número de símbolos que la forman.',
      ),
      const FormulaBlock(
        label: 'Longitud de una cadena:',
        formula: '|w| = número de símbolos en w',
      ),
      const ExampleBlock(
        title: 'Ejemplos con Σ = {a, b}:',
        items: [
          ExItem('w = abba', '|w| = 4'),
          ExItem('w = aaa',  '|w| = 3'),
          ExItem('w = b',    '|w| = 1'),
          ExItem('Propiedad', '|uv| = |u| + |v|'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'La Cadena Vacía λ (o ε)',
    blocks: [
      const TextBlock(
        'La cadena vacía, denotada λ (lambda) o ε (epsilon), es la '
        'única cadena de longitud cero. Actúa como el elemento neutro '
        'de la concatenación.',
      ),
      const DefinitionBlock('λ es la cadena sin ningún símbolo. Su longitud es |λ| = 0.'),
      const BulletBlock(
        title: 'Propiedades de λ:',
        items: [
          '|λ| = 0  →  longitud cero',
          'w·λ = λ·w = w  →  neutro de concatenación',
          'λ ∈ Σ* para cualquier alfabeto Σ',
          'λ ∉ Σ+ cuando Σ ≠ ∅',
        ],
      ),
      const FormulaBlock(label: 'Potencias de una cadena:', formula: 'wⁿ = w·w·…·w (n veces)\nw⁰ = λ'),
    ],
  ),
  TheoryCard(
    title: 'Σⁿ y Cardinalidad',
    blocks: [
      const TextBlock(
        'El conjunto Σⁿ contiene todas las cadenas de longitud exactamente n '
        'que se pueden formar con el alfabeto Σ. Su cardinalidad es |Σ|ⁿ.',
      ),
      const FormulaBlock(label: 'Cardinalidad de Σⁿ:', formula: '|Σⁿ| = |Σ|ⁿ'),
      const ExampleBlock(
        title: 'Con Σ = {0, 1}:',
        items: [
          ExItem('Σ⁰', '= {λ}  →  1 cadena'),
          ExItem('Σ¹', '= {0, 1}  →  2 cadenas'),
          ExItem('Σ²', '= {00, 01, 10, 11}  →  4 cadenas'),
          ExItem('Σⁿ', '→  2ⁿ cadenas'),
        ],
      ),
    ],
  ),
];

final _u1Topic1 = <TheoryCard>[
  TheoryCard(
    title: 'Concatenación de Cadenas',
    blocks: [
      const TextBlock(
        'La concatenación de dos cadenas u y v, escrita uv, es la cadena '
        'formada colocando los símbolos de v a continuación de los de u.',
      ),
      const FormulaBlock(
        label: 'Si u = a₁…aₙ y v = b₁…bₘ:',
        formula: 'uv = a₁…aₙb₁…bₘ\n|uv| = |u| + |v|',
      ),
      const ExampleBlock(
        title: 'Ejemplos:',
        items: [
          ExItem('u=abb, v=ba', 'uv = abbba'),
          ExItem('u=abc, v=λ',  'uv = abc'),
          ExItem('Asociativa',  '(uv)w = u(vw) ✓'),
          ExItem('No conmutativa', 'uv ≠ vu en general'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Potencias de Cadenas',
    blocks: [
      const TextBlock('La n-ésima potencia de una cadena w se define recursivamente: w⁰ = λ, wⁿ = wⁿ⁻¹·w.'),
      const FormulaBlock(label: 'Longitud de potencia:', formula: '|wⁿ| = n · |w|'),
      const ExampleBlock(
        title: 'Con w = ab:',
        items: [
          ExItem('w⁰', '= λ'),
          ExItem('w¹', '= ab'),
          ExItem('w²', '= abab'),
          ExItem('w³', '= ababab'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Lenguajes Formales',
    blocks: [
      const TextBlock(
        'Un lenguaje L sobre un alfabeto Σ es cualquier subconjunto de Σ*. '
        'Los lenguajes pueden ser finitos o infinitos.',
      ),
      const DefinitionBlock('L ⊆ Σ*. El lenguaje vacío es ∅; el lenguaje universal es Σ*.'),
      const BulletBlock(
        title: 'Ejemplos:',
        items: [
          'L = {λ, a, aa, aaa, …} = a*',
          'L = {w ∈ {0,1}* | w tiene longitud par}',
          'L = {aⁿbⁿ | n ≥ 0}  →  infinito, no regular',
          'L = ∅  →  lenguaje vacío (sin cadenas)',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Concatenación de Lenguajes',
    blocks: [
      const TextBlock('La concatenación de dos lenguajes L₁ y L₂ produce todas las cadenas xy donde x ∈ L₁ e y ∈ L₂.'),
      const FormulaBlock(label: 'Concatenación:', formula: 'L₁·L₂ = {xy | x ∈ L₁, y ∈ L₂}'),
      const ExampleBlock(
        title: 'Con L₁ = {a, aa} y L₂ = {b, bb}:',
        items: [
          ExItem('L₁·L₂', '= {ab, abb, aab, aabb}'),
          ExItem('Lⁿ', '= L·L·…·L (n veces)'),
          ExItem('L⁰', '= {λ}'),
        ],
      ),
    ],
  ),
];

final _u1Topic2 = <TheoryCard>[
  TheoryCard(
    title: 'Clausura de Kleene Σ*',
    blocks: [
      const TextBlock(
        'La clausura de Kleene de un lenguaje L, escrita L*, es la unión de todas '
        'las potencias de L incluyendo L⁰ = {λ}. Es el lenguaje de todas las '
        'concatenaciones finitas de cadenas de L.',
      ),
      const FormulaBlock(label: 'Definición:', formula: 'L* = L⁰ ∪ L¹ ∪ L² ∪ … = ⋃ Lⁿ (n ≥ 0)'),
      const ExampleBlock(
        title: 'Con Σ = {a, b}:',
        items: [
          ExItem('Σ*', '= {λ, a, b, aa, ab, ba, bb, …}'),
          ExItem('λ', '∈ Σ* siempre'),
          ExItem('{a}*', '= {λ, a, aa, aaa, …} = aⁿ, n ≥ 0'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Clausura Positiva Σ+',
    blocks: [
      const TextBlock('La clausura positiva L+ es como L* pero excluye la cadena vacía cuando L no la contiene.'),
      const FormulaBlock(label: 'Definición:', formula: 'L+ = L¹ ∪ L² ∪ … = ⋃ Lⁿ (n ≥ 1)\nL+ = L* \\ {λ}  si λ ∉ L'),
      const BulletBlock(
        title: 'Diferencias clave:',
        items: [
          'λ ∈ L* siempre (para cualquier L)',
          'λ ∈ L+ solo si λ ∈ L',
          'Σ+ = Σ* \\ {λ}  cuando Σ ≠ ∅',
          'L* = L+ ∪ {λ}',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Propiedades de la Clausura de Kleene',
    blocks: [
      const TextBlock('Las propiedades algebraicas de * permiten simplificar y razonar sobre expresiones regulares.'),
      const BulletBlock(
        title: 'Propiedades fundamentales:',
        items: [
          '(L*)* = L*  →  idempotente',
          'L*·L* = L*  →  cerradura bajo concat.',
          '(L+)* = L*  →  la clausura absorbe',
          'L+ ⊆ L*  →  subconjunto siempre',
          'λ ∈ L*  →  siempre verdadero',
        ],
      ),
      const ExampleBlock(
        title: 'Verificación:',
        items: [
          ExItem('({a}+)*', '= {a}* ✓'),
          ExItem('{a}*·{a}*', '= {a}* ✓'),
          ExItem('{a}+·{a}+', '⊆ {a}+ pero ≠ {a}+'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Σ* como Universo de Cadenas',
    blocks: [
      const TextBlock(
        'El conjunto Σ* es el universo de todas las cadenas posibles sobre un alfabeto. '
        'Todo lenguaje es un subconjunto de Σ*. Σ* es infinito enumerable cuando Σ ≠ ∅.',
      ),
      const FormulaBlock(label: 'Σ* como unión:', formula: 'Σ* = ⋃ Σⁿ (n = 0, 1, 2, …)'),
      const BulletBlock(
        title: 'Propiedades de Σ*:',
        items: [
          'Σ* es infinito enumerable (listable)',
          'Todo L ⊆ Σ* es un lenguaje formal',
          'El número de lenguajes sobre Σ es 2^|Σ*| = no enumerable',
          'Σ* = Σ⁰ ∪ Σ¹ ∪ Σ² ∪ …',
        ],
      ),
    ],
  ),
];

final _u1Topic3 = <TheoryCard>[
  TheoryCard(
    title: 'Operaciones sobre Lenguajes',
    blocks: [
      const TextBlock('Los lenguajes formales admiten operaciones de conjunto (unión, intersección, complemento) y operaciones propias de cadenas (concatenación, reflexión, clausura).'),
      const BulletBlock(
        title: 'Operaciones principales:',
        items: [
          'Unión: L₁ ∪ L₂ = {w | w ∈ L₁ o w ∈ L₂}',
          'Intersección: L₁ ∩ L₂ = {w | w ∈ L₁ y w ∈ L₂}',
          'Complemento: L̄ = Σ* \\ L',
          'Reflexión: Lᴿ = {wᴿ | w ∈ L}',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Reflexión de Lenguajes',
    blocks: [
      const TextBlock('La reflexión (o reversa) de una cadena w = a₁a₂…aₙ es wᴿ = aₙ…a₂a₁. La reflexión de un lenguaje L es Lᴿ = {wᴿ | w ∈ L}.'),
      const FormulaBlock(label: 'Propiedad distributiva:', formula: '(L₁·L₂)ᴿ = L₂ᴿ·L₁ᴿ'),
      const ExampleBlock(
        title: 'Ejemplo:',
        items: [
          ExItem('w = abba', 'wᴿ = abba (palíndromo)'),
          ExItem('w = abc',  'wᴿ = cba'),
          ExItem('(ab·cd)ᴿ', '= (cd)ᴿ·(ab)ᴿ = dc·ba'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Complemento de Lenguajes',
    blocks: [
      const TextBlock('El complemento de un lenguaje L respecto a Σ* contiene exactamente las cadenas de Σ* que NO están en L.'),
      const FormulaBlock(label: 'Complemento:', formula: 'L̄ = Σ* \\ L = {w ∈ Σ* | w ∉ L}'),
      const ExampleBlock(
        title: 'Con Σ = {a, b}:',
        items: [
          ExItem('L = {w | |w| es par}', 'L̄ = {w | |w| es impar}'),
          ExItem('L = ∅', 'L̄ = Σ*'),
          ExItem('L = Σ*', 'L̄ = ∅'),
          ExItem('(L̄)̄', '= L  →  doble complemento'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Lenguajes Finitos e Infinitos',
    blocks: [
      const TextBlock('Un lenguaje es finito si tiene un número finito de cadenas, e infinito en caso contrario. Los lenguajes regulares pueden ser finitos o infinitos.'),
      const BulletBlock(
        title: 'Clasificación:',
        items: [
          'Finito: L = {λ, a, ab, abc}  →  4 cadenas',
          'Infinito regular: L = a*b  →  {b, ab, aab, …}',
          'Infinito no regular: L = {aⁿbⁿ | n ≥ 0}',
          'Todo lenguaje finito es regular',
        ],
      ),
      const TextBlock('Los lenguajes finitos siempre son regulares porque podemos construir un AFD que acepte exactamente cada cadena verificando símbolo por símbolo.'),
    ],
  ),
];

final _u2Topic0 = <TheoryCard>[
  TheoryCard(
    title: 'Definición Formal del AFD',
    blocks: [
      const TextBlock(
        'Un Autómata Finito Determinista (AFD) es un modelo matemático de cómputo '
        'que reconoce lenguajes regulares. Se define mediante 5 componentes precisos.',
      ),
      const DefinitionBlock(
        'M = (Q, Σ, δ, q₀, F) donde:\n'
        '  Q = conjunto finito de estados\n'
        '  Σ = alfabeto de entrada\n'
        '  δ: Q×Σ → Q = función de transición\n'
        '  q₀ ∈ Q = estado inicial\n'
        '  F ⊆ Q = estados de aceptación',
      ),
      const TextBlock(
        'La función δ es TOTAL: debe estar definida para cada par (estado, símbolo). '
        'Si no hay transición natural, se añade un estado trampa (pozo) que absorbe '
        'todas las entradas sin aceptar.',
      ),
    ],
  ),
  TheoryCard(
    title: 'Estados y Transiciones',
    blocks: [
      const TextBlock(
        'Cada estado representa una "condición" o "memoria" del autómata. '
        'Las transiciones describen cómo cambiar de estado al leer un símbolo.',
      ),
      const BulletBlock(
        title: 'Representaciones del AFD:',
        items: [
          'Diagrama de transición: grafo dirigido con estados como nodos',
          'Estado inicial: flecha entrante sin origen',
          'Estado de aceptación: círculo doble',
          'Tabla de transición: filas = estados, columnas = símbolos',
        ],
      ),
      const ExampleBlock(
        title: 'AFD que acepta cadenas terminadas en a:',
        items: [
          ExItem('Q',  '= {q0, q1}'),
          ExItem('q0 →a→ q1', 'q0 →b→ q0'),
          ExItem('q1 →a→ q1', 'q1 →b→ q0'),
          ExItem('F',  '= {q1}'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Función de Transición Extendida δ̂',
    blocks: [
      const TextBlock(
        'La función de transición extendida δ̂ (delta-hat) generaliza δ para procesar '
        'cadenas completas en lugar de símbolos individuales. Se define recursivamente.',
      ),
      const FormulaBlock(
        label: 'Definición recursiva:',
        formula: 'δ̂(q, λ) = q\nδ̂(q, wa) = δ(δ̂(q, w), a)',
      ),
      const TextBlock(
        'Un AFD M acepta una cadena w si y solo si δ̂(q₀, w) ∈ F. '
        'El lenguaje aceptado por M es L(M) = {w ∈ Σ* | δ̂(q₀, w) ∈ F}.',
      ),
    ],
  ),
  TheoryCard(
    title: 'El Lenguaje de un AFD',
    blocks: [
      const TextBlock('El lenguaje aceptado por un AFD M es el conjunto de todas las cadenas que llevan al autómata de q₀ a algún estado de aceptación.'),
      const FormulaBlock(label: 'Lenguaje aceptado:', formula: 'L(M) = {w ∈ Σ* | δ̂(q₀, w) ∈ F}'),
      const BulletBlock(
        title: 'Pasos para verificar si w ∈ L(M):',
        items: [
          '1. Partir del estado inicial q₀',
          '2. Leer cada símbolo de w de izquierda a derecha',
          '3. Aplicar δ en cada paso',
          '4. Si el estado final ∈ F → aceptar; si no → rechazar',
        ],
      ),
    ],
  ),
];

final _u2Topic1 = <TheoryCard>[
  TheoryCard(
    title: 'Tablas de Transición',
    blocks: [
      const TextBlock('La tabla de transición es una representación tabular del AFD. Cada fila es un estado y cada columna es un símbolo del alfabeto.'),
      const ExampleBlock(
        title: 'Tabla para AFD con Σ = {a, b}:',
        items: [
          ExItem('Estado / a / b', '(encabezado)'),
          ExItem('→ q0', 'q1 / q0'),
          ExItem('* q1', 'q1 / q0'),
          ExItem('→ = inicial', '* = aceptación'),
        ],
      ),
      const TextBlock('La tabla es equivalente al diagrama de transición y facilita la implementación en software. Cada celda contiene exactamente un estado (determinismo).'),
    ],
  ),
  TheoryCard(
    title: 'Traza de Ejecución',
    blocks: [
      const TextBlock('Una traza muestra paso a paso cómo un AFD procesa una cadena, indicando el estado actual después de leer cada símbolo.'),
      const ExampleBlock(
        title: 'Traza de "abba" en AFD (termina en a):',
        items: [
          ExItem('Estado inicial', 'q0'),
          ExItem('Lee a', '→ q1'),
          ExItem('Lee b', '→ q0'),
          ExItem('Lee b', '→ q0'),
          ExItem('Lee a', '→ q1 ∈ F ✓ ACEPTA'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Diseño de AFDs',
    blocks: [
      const TextBlock('El diseño de un AFD requiere identificar qué "información" necesita el autómata recordar. Cada estado representa un conjunto de condiciones sobre la entrada leída hasta ese punto.'),
      const BulletBlock(
        title: 'Estrategia de diseño:',
        items: [
          '1. Identificar la condición que debe recordar el AFD',
          '2. Crear un estado por cada condición distinta',
          '3. Definir transiciones según cómo cambia la condición',
          '4. Marcar como aceptación los estados que cumplen el objetivo',
          '5. Añadir estado trampa para transiciones faltantes',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'AFD para Múltiplos en Binario',
    blocks: [
      const TextBlock('Un uso práctico importante: construir AFDs que reconozcan números binarios divisibles por k. El estado representa el residuo del número leído hasta ahora.'),
      const ExampleBlock(
        title: 'AFD para múltiplos de 3 en binario:',
        items: [
          ExItem('q0 (res=0)', 'Con 0→q0, con 1→q1  ← inicial y aceptación'),
          ExItem('q1 (res=1)', 'Con 0→q2, con 1→q0'),
          ExItem('q2 (res=2)', 'Con 0→q1, con 1→q2'),
          ExItem('Traza "110"', 'q0→q1→q3→q0 ✓ (6 es múltiplo de 3)'),
        ],
      ),
    ],
  ),
];

final _u2Topic2 = <TheoryCard>[
  TheoryCard(
    title: 'Procesamiento de Cadenas',
    blocks: [
      const TextBlock('El procesamiento de cadenas en un AFD simula la lectura de entrada real en un computador finito. Cada símbolo leído causa exactamente una transición.'),
      const BulletBlock(
        title: 'Tipos de comportamiento:',
        items: [
          'Cadena aceptada: δ̂(q₀, w) ∈ F',
          'Cadena rechazada: δ̂(q₀, w) ∉ F',
          'Estado trampa: estado de rechazo sin salida',
          'Procesamiento determinista: un único camino posible',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'AFD para Paridad',
    blocks: [
      const TextBlock('Un AFD con dos estados puede contar la paridad de un símbolo en la entrada. El estado representa "hemos visto un número par o impar" del símbolo de interés.'),
      const ExampleBlock(
        title: 'AFD para número PAR de 0s (Σ = {0, 1}):',
        items: [
          ExItem('q0 (par) →0→ q1', 'q0 →1→ q0  ← F = {q0}'),
          ExItem('q1 (impar) →0→ q0', 'q1 →1→ q1'),
          ExItem('"0101"', 'q0→q1→q1→q0→q0 ✓ ACEPTA'),
          ExItem('"001"',   'q0→q1→q0→q0 ✓ ACEPTA'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Demostración por Construcción',
    blocks: [
      const TextBlock('Para demostrar que un lenguaje es regular, basta exhibir un AFD que lo reconozca. Esta es la "demostración constructiva".'),
      const BulletBlock(
        title: 'Pasos de la demostración:',
        items: [
          '1. Describir formalmente el lenguaje L',
          '2. Identificar la información mínima necesaria',
          '3. Construir el AFD M con esa información',
          '4. Demostrar L(M) = L (usualmente por inducción sobre |w|)',
        ],
      ),
      const TextBlock('La demostración de L(M) = L tiene dos partes: (⊆) si M acepta w entonces w ∈ L; (⊇) si w ∈ L entonces M acepta w.'),
    ],
  ),
  TheoryCard(
    title: 'Estados Accesibles y Reducción',
    blocks: [
      const TextBlock('Un estado es accesible si existe alguna cadena que lleve al autómata a ese estado desde q₀. Los estados inaccesibles pueden eliminarse sin cambiar L(M).'),
      const FormulaBlock(label: 'Conjunto de accesibles:', formula: 'Acc = {q | ∃w: δ̂(q₀,w) = q}'),
      const BulletBlock(
        title: 'Algoritmo de accesibilidad:',
        items: [
          '1. Iniciar con {q₀}',
          '2. Para cada estado q en el conjunto y cada a ∈ Σ, agregar δ(q,a)',
          '3. Repetir hasta que no haya cambios',
          '4. Eliminar estados no alcanzados',
        ],
      ),
    ],
  ),
];

final _u2Topic3 = <TheoryCard>[
  TheoryCard(
    title: 'Cerradura bajo Complemento',
    blocks: [
      const TextBlock(
        'La clase de lenguajes regulares es cerrada bajo complemento: '
        'si L es regular, entonces L̄ también es regular.',
      ),
      const DefinitionBlock('Dado M = (Q, Σ, δ, q₀, F), el AFD para L̄ es:\nM̄ = (Q, Σ, δ, q₀, Q\\F)'),
      const TextBlock('Solo intercambiamos los estados de aceptación. La función de transición δ permanece idéntica.'),
      const ExampleBlock(
        title: 'Si L = {w | w termina en 1}:',
        items: [
          ExItem('M acepta', 'cadenas que terminan en 1'),
          ExItem('M̄ acepta', 'cadenas que NO terminan en 1'),
          ExItem('F → Q\\F', 'intercambiar aceptación'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Cerradura bajo Unión e Intersección',
    blocks: [
      const TextBlock('Si L₁ y L₂ son regulares, L₁ ∪ L₂ y L₁ ∩ L₂ también son regulares.'),
      const FormulaBlock(label: 'Construcción de producto (para L₁ ∩ L₂):', formula: 'M = (Q₁×Q₂, Σ, δ, (q₀₁,q₀₂), F₁×F₂)'),
      const BulletBlock(
        title: 'Para L₁ ∪ L₂:',
        items: [
          'F_unión = {(p,q) | p∈F₁ ∨ q∈F₂}',
          'δ((p,q), a) = (δ₁(p,a), δ₂(q,a))',
          'El AFD simula ambos autómatas en paralelo',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Cerradura bajo Concatenación',
    blocks: [
      const TextBlock('La concatenación de dos lenguajes regulares L₁·L₂ es también regular. La construcción requiere AFNs como paso intermedio.'),
      const BulletBlock(
        title: 'Resumen de propiedades de cerradura:',
        items: [
          'Complemento: L̄  →  CERRADO',
          'Unión: L₁ ∪ L₂  →  CERRADO',
          'Intersección: L₁ ∩ L₂  →  CERRADO',
          'Concatenación: L₁·L₂  →  CERRADO',
          'Clausura de Kleene: L*  →  CERRADO',
          'Reflexión: Lᴿ  →  CERRADO',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Importancia de las Propiedades de Cerradura',
    blocks: [
      const TextBlock('Las propiedades de cerradura permiten demostrar que lenguajes complejos son regulares (combinando regulares simples) o NO son regulares (por contradicción).'),
      const ExampleBlock(
        title: 'Uso práctico:',
        items: [
          ExItem('L₁ = {w | #₀(w) es par}', 'regular'),
          ExItem('L₂ = {w | #₁(w) es par}', 'regular'),
          ExItem('L₁ ∩ L₂', 'regular por cerradura ✓'),
        ],
      ),
    ],
  ),
];

// ═════════════════════════════════════════════════════════════════════════════
// UNIDAD 3: AF No Deterministas (AFN)
// ═════════════════════════════════════════════════════════════════════════════

// ── Tema 0: Diferencias entre AFN y AFD ──────────────────────────────────────

final _u3Topic0 = <TheoryCard>[
  TheoryCard(
    title: 'AFN: Autómata Finito No Determinista',
    blocks: [
      const TextBlock(
        'Un AFN permite que en un estado existan múltiples transiciones con el '
        'mismo símbolo, o incluso ninguna. En lugar de un único camino de cómputo, '
        'el AFN explora "todos los caminos posibles" en paralelo.',
      ),
      const DefinitionBlock(
        'M = (Q, Σ, Δ, q₀, F) donde:\n'
        '  Δ: Q×Σ → 𝒫(Q) es la función de transición NO determinista\n'
        '  Δ(q, a) es un CONJUNTO de estados (puede ser ∅)',
      ),
      const BulletBlock(
        title: 'Diferencias clave AFD vs AFN:',
        items: [
          'AFD: δ(q,a) es un único estado  →  AFN: Δ(q,a) es un conjunto',
          'AFD: sin transiciones vacías  →  AFN: puede tener λ-transiciones',
          'AFD: un camino de cómputo  →  AFN: árbol de caminos',
          'Potencia expresiva: EQUIVALENTES (Teorema de Rabin-Scott)',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Aceptación en el AFN',
    blocks: [
      const TextBlock(
        'Un AFN acepta una cadena w si EXISTE al menos un camino de cómputo '
        'que conduce a un estado de aceptación. Basta con que un solo camino '
        'funcione; todos los demás pueden fallar.',
      ),
      const FormulaBlock(
        label: 'Función de transición extendida:',
        formula: 'Δ̂(q, λ) = {q}\nΔ̂(q, wa) = ⋃{Δ(p,a) | p ∈ Δ̂(q,w)}',
      ),
      const TextBlock(
        'L(M) = {w | Δ̂(q₀, w) ∩ F ≠ ∅}. '
        'La cadena se acepta si alguno de los estados de llegada es de aceptación.',
      ),
    ],
  ),
  TheoryCard(
    title: 'Ventajas del No-Determinismo',
    blocks: [
      const TextBlock(
        'Aunque los AFNs no son más poderosos que los AFDs (reconocen los mismos '
        'lenguajes), son mucho más FÁCILES de diseñar para ciertos lenguajes. '
        'El no-determinismo funciona como un "adivino perfecto".',
      ),
      const ExampleBlock(
        title: 'AFN para "termina en ab" (Σ = {a,b}):',
        items: [
          ExItem('q0 →a→ {q0,q1}', 'q0 →b→ {q0}'),
          ExItem('q1 →b→ {q2}',    'q2 = aceptación'),
          ExItem('Acepta "aab"',    'q0→q0→q1→q2 ✓'),
          ExItem('AFD equivalente', 'requeriría 4 estados'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Definición Formal Comparativa',
    blocks: [
      const TextBlock('La única diferencia formal entre AFD y AFN es el codominio de la función de transición. Todo lo demás es idéntico.'),
      const BulletBlock(
        title: 'Comparación formal:',
        items: [
          'AFD: δ: Q × Σ → Q  (un estado)',
          'AFN: Δ: Q × Σ → 𝒫(Q)  (conjunto de estados)',
          'AFN-λ: Δ: Q × (Σ ∪ {λ}) → 𝒫(Q)  (con vacías)',
          'Los tres reconocen exactamente los lenguajes regulares',
        ],
      ),
      const TextBlock('Esto significa que los lenguajes regulares tienen cuatro descripciones equivalentes: AFD, AFN, AFN-λ y Expresiones Regulares.'),
    ],
  ),
];

// ── Tema 1: Transiciones vacías (λ-transiciones) ──────────────────────────────

final _u3Topic1 = <TheoryCard>[
  TheoryCard(
    title: 'Transiciones λ (Epsilon)',
    blocks: [
      const TextBlock(
        'Una λ-transición (también llamada ε-transición) permite al autómata '
        'cambiar de estado SIN consumir ningún símbolo de la entrada. '
        'Se denota Δ(q, λ) = {p₁, p₂, …}.',
      ),
      const DefinitionBlock(
        'Un AFN-λ es un AFN donde la función de transición también admite λ como entrada:\n'
        'Δ: Q × (Σ ∪ {λ}) → 𝒫(Q)',
      ),
      const BulletBlock(
        title: 'Utilidad de las λ-transiciones:',
        items: [
          'Simplificar la construcción de autómatas',
          'Conectar autómatas en cadena (concatenación)',
          'Implementar la construcción de Thompson (ER→AFN)',
          'Expresar "saltos" opcionales entre estados',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'λ-Clausura',
    blocks: [
      const TextBlock(
        'La λ-clausura de un estado q, escrita λ-CLAUSURA(q), es el conjunto de '
        'todos los estados alcanzables desde q usando SOLO λ-transiciones '
        '(sin consumir ningún símbolo).',
      ),
      const FormulaBlock(
        label: 'λ-clausura de un conjunto S:',
        formula: 'λ-CL(S) = ⋃{λ-CL(q) | q ∈ S}',
      ),
      const ExampleBlock(
        title: 'Cálculo de λ-clausura:',
        items: [
          ExItem('q0 →λ→ {q1}', 'q1 →λ→ {q2}'),
          ExItem('λ-CL({q0})', '= {q0, q1, q2}'),
          ExItem('Intuición', 'todos los alcanzables "gratis"'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Eliminación de λ-Transiciones',
    blocks: [
      const TextBlock(
        'Todo AFN-λ puede convertirse a un AFN equivalente sin λ-transiciones '
        '(y luego a un AFD). El proceso usa las λ-clausuras para "absorber" '
        'las transiciones vacías.',
      ),
      const BulletBlock(
        title: 'Algoritmo de eliminación:',
        items: [
          '1. Calcular λ-CL(q) para cada estado q',
          '2. Nueva transición: Δ\'(q,a) = λ-CL( ⋃{Δ(p,a) | p ∈ λ-CL(q)} )',
          '3. q es de aceptación si λ-CL(q) ∩ F ≠ ∅',
          '4. Eliminar todas las λ-transiciones del resultado',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Construcción de Thompson',
    blocks: [
      const TextBlock(
        'La construcción de Thompson convierte una Expresión Regular en un AFN-λ '
        'de forma sistemática. Es la base de la mayoría de motores de expresiones '
        'regulares en lenguajes de programación.',
      ),
      const BulletBlock(
        title: 'Reglas de Thompson:',
        items: [
          'Símbolo a: q₀ →a→ q₁',
          'Unión r|s: nuevo inicio con λ a inicio de r e inicio de s',
          'Concatenación rs: final de r conectado con λ a inicio de s',
          'Kleene r*: nuevo inicio/fin con λ, bucle λ al final de r',
        ],
      ),
      const TextBlock('Cada construcción preserva la propiedad de tener exactamente un estado inicial y un estado final. El AFN resultante tiene O(|r|) estados.'),
    ],
  ),
];

// ── Tema 2: Construcción de Subconjuntos (AFN → AFD) ──────────────────────────

final _u3Topic2 = <TheoryCard>[
  TheoryCard(
    title: 'Motivación: AFN → AFD',
    blocks: [
      const TextBlock(
        'Los AFNs son más fáciles de diseñar, pero los computadores necesitan '
        'AFDs (decisiones deterministas). La construcción de subconjuntos convierte '
        'cualquier AFN en un AFD equivalente.',
      ),
      const DefinitionBlock(
        'Idea clave: cada estado del AFD representa un CONJUNTO de estados del AFN '
        'que el AFN podría estar ocupando simultáneamente.',
      ),
      const TextBlock(
        'Si el AFN tiene n estados, el AFD puede tener hasta 2ⁿ estados '
        '(un estado por cada subconjunto de Q). En la práctica, solo se alcanzan '
        'los subconjuntos accesibles desde el estado inicial.',
      ),
    ],
  ),
  TheoryCard(
    title: 'Algoritmo de Construcción de Subconjuntos',
    blocks: [
      const BulletBlock(
        title: 'Pasos del algoritmo:',
        items: [
          '1. Estado inicial del AFD = λ-CL({q₀})',
          '2. Para cada subconjunto S y cada a ∈ Σ:',
          '   δ_AFD(S, a) = λ-CL( ⋃{Δ(q,a) | q ∈ S} )',
          '3. S es estado de aceptación si S ∩ F_AFN ≠ ∅',
          '4. Repetir hasta no generar estados nuevos',
        ],
      ),
      const TextBlock(
        'Solo se procesan los subconjuntos alcanzables, lo que en muchos casos '
        'reduce drásticamente el número de estados del AFD resultante.',
      ),
    ],
  ),
  TheoryCard(
    title: 'Ejemplo: Subconjuntos Paso a Paso',
    blocks: [
      const TextBlock('Convertir el AFN que acepta cadenas terminadas en "ab" (Σ = {a,b}).'),
      const ExampleBlock(
        title: 'Tabla de subconjuntos:',
        items: [
          ExItem('AFN: q0→a→{q0,q1}, q1→b→{q2}', ''),
          ExItem('{q0} →a→', '{q0,q1}'),
          ExItem('{q0} →b→', '{q0}'),
          ExItem('{q0,q1} →a→', '{q0,q1}'),
          ExItem('{q0,q1} →b→', '{q0,q2}  ← ACEPTA'),
        ],
      ),
      const TextBlock('El AFD resultante tiene 3 estados accesibles en lugar de los 2⁳ = 8 posibles subconjuntos.'),
    ],
  ),
  TheoryCard(
    title: 'Complejidad y Optimalidad',
    blocks: [
      const TextBlock(
        'La construcción de subconjuntos puede producir un AFD exponencialmente mayor '
        'que el AFN original. En el peor caso, el AFD tiene 2ⁿ estados para un AFN '
        'de n estados. Este blowup es inevitable en el peor caso.',
      ),
      const ExampleBlock(
        title: 'Ejemplo de blowup exponencial:',
        items: [
          ExItem('L = {w | el n-ésimo símbolo desde el final es a}', ''),
          ExItem('AFN con n+1 estados', '→  AFD con 2ⁿ estados mínimos'),
          ExItem('n=3, Σ={a,b}', 'AFD requiere 8 estados'),
        ],
      ),
      const TextBlock('Después de la construcción de subconjuntos, se puede minimizar el AFD usando el algoritmo de Hopcroft para obtener el AFD de mínimo número de estados.'),
    ],
  ),
];

// ── Tema 3: Minimización de estados ──────────────────────────────────────────

final _u3Topic3 = <TheoryCard>[
  TheoryCard(
    title: 'Estados Equivalentes',
    blocks: [
      const TextBlock(
        'Dos estados p y q son equivalentes (indistinguibles) si el autómata se '
        'comporta de la misma forma desde ambos: para toda cadena w, p y q '
        'llevan a aceptación o rechazo simultáneamente.',
      ),
      const DefinitionBlock(
        'p ≡ q  ssi  ∀w ∈ Σ*: δ̂(p,w) ∈ F  ↔  δ̂(q,w) ∈ F',
      ),
      const BulletBlock(
        title: 'Estados distinguibles:',
        items: [
          'p ≇ q si ∃w: uno acepta w y el otro no',
          'λ distingue a p y q si exactamente uno ∈ F',
          'Los estados de aceptación y no-aceptación siempre son distinguibles',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Algoritmo de Minimización (Llenado de Tabla)',
    blocks: [
      const BulletBlock(
        title: 'Algoritmo de Hopcroft / Tabla de distinguibilidad:',
        items: [
          '1. Crear tabla con todos los pares (p,q), p < q',
          '2. Marcar pares {f, nf} donde f∈F y nf∉F (o viceversa)',
          '3. Para cada par {p,q} no marcado: si ∃a: {δ(p,a), δ(q,a)} marcado → marcar {p,q}',
          '4. Repetir paso 3 hasta estabilidad',
          '5. Pares no marcados = estados equivalentes → fusionar',
        ],
      ),
      const TextBlock('El AFD mínimo es ÚNICO (salvo isomorfismo) para cada lenguaje regular. Esta es una propiedad importante de los lenguajes regulares.'),
    ],
  ),
  TheoryCard(
    title: 'Construcción del AFD Mínimo',
    blocks: [
      const TextBlock('Después de identificar los pares de estados equivalentes, se construye el AFD mínimo fusionando cada clase de equivalencia en un único estado.'),
      const BulletBlock(
        title: 'Pasos de construcción:',
        items: [
          '1. Identificar clases de equivalencia [q] = {p | p ≡ q}',
          '2. Estado nuevo = cada clase de equivalencia',
          '3. Transición: δ_min([q], a) = [δ(q, a)]',
          '4. Inicial: [q₀]; Aceptación: {[f] | f ∈ F}',
          '5. Eliminar estados inaccesibles',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Simplificación Práctica',
    blocks: [
      const TextBlock(
        'La minimización tiene dos pasos previos importantes: eliminar estados '
        'inaccesibles (desde q₀) y estados muertos (que nunca llevan a aceptación). '
        'Esto simplifica la tabla y reduce el trabajo.',
      ),
      const ExampleBlock(
        title: 'Proceso completo de simplificación:',
        items: [
          ExItem('Paso 1', 'Eliminar estados inaccesibles'),
          ExItem('Paso 2', 'Eliminar estados muertos (no coaccessibles)'),
          ExItem('Paso 3', 'Aplicar algoritmo de tabla de pares'),
          ExItem('Paso 4', 'Fusionar clases de equivalencia'),
        ],
      ),
      const TextBlock('Un AFD completo (con estado trampa) siempre puede minimizarse. El estado trampa puede aparecer o desaparecer durante la minimización.'),
    ],
  ),
];

// ═════════════════════════════════════════════════════════════════════════════
// UNIDAD 4: Expresiones Regulares y Gramáticas
// ═════════════════════════════════════════════════════════════════════════════

// ── Tema 0: Operadores básicos de ER ─────────────────────────────────────────

final _u4Topic0 = <TheoryCard>[
  TheoryCard(
    title: '¿Qué es una Expresión Regular?',
    blocks: [
      const TextBlock(
        'Una expresión regular (ER) es una notación algebraica compacta para '
        'describir lenguajes regulares. Son la base de las búsquedas de texto en '
        'editores, lenguajes de programación y herramientas como grep.',
      ),
      const DefinitionBlock(
        'Las ER sobre Σ se definen inductivamente:\n'
        '  • ∅ es una ER  (lenguaje vacío)\n'
        '  • λ es una ER  (solo la cadena vacía)\n'
        '  • a ∈ Σ es una ER  (símbolo individual)\n'
        '  • Si r, s son ER → (r+s), (r·s), (r*) también lo son',
      ),
    ],
  ),
  TheoryCard(
    title: 'Operador de Unión: r + s (o r | s)',
    blocks: [
      const TextBlock('La unión r + s describe el lenguaje de todas las cadenas que pertenecen al lenguaje de r O al lenguaje de s (o a ambos).'),
      const FormulaBlock(label: 'Semántica:', formula: 'L(r + s) = L(r) ∪ L(s)'),
      const ExampleBlock(
        title: 'Ejemplos:',
        items: [
          ExItem('a + b', 'L = {a, b}'),
          ExItem('aa + bb', 'L = {aa, bb}'),
          ExItem('0 + 1', 'L = {0, 1}  →  Σ para binario'),
          ExItem('a + λ', 'L = {λ, a}  →  "a" es opcional'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Operador de Concatenación: r·s (o rs)',
    blocks: [
      const TextBlock('La concatenación r·s describe el lenguaje de todas las cadenas formadas por una cadena de L(r) seguida de una de L(s).'),
      const FormulaBlock(label: 'Semántica:', formula: 'L(r·s) = L(r)·L(s) = {xy | x ∈ L(r), y ∈ L(s)}'),
      const ExampleBlock(
        title: 'Ejemplos:',
        items: [
          ExItem('ab', 'L = {ab}'),
          ExItem('(a+b)(a+b)', 'L = {aa, ab, ba, bb} = Σ²'),
          ExItem('a*b', 'L = {b, ab, aab, aaab, …}'),
          ExItem('(0+1)*0', 'L = binarios que terminan en 0'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Operador Estrella de Kleene: r*',
    blocks: [
      const TextBlock('La clausura de Kleene r* describe el lenguaje de todas las concatenaciones finitas (incluyendo cero) de cadenas de L(r).'),
      const FormulaBlock(label: 'Semántica:', formula: 'L(r*) = L(r)* = {λ} ∪ L(r) ∪ L(r)² ∪ …'),
      const BulletBlock(
        title: 'Variantes y propiedades:',
        items: [
          'r+ = r·r*  →  clausura positiva (una o más)',
          'r? = r + λ  →  opcional (cero o una vez)',
          '∅* = {λ}  →  caso especial',
          'λ* = {λ}  →  caso especial',
          '(r*)* = r*  →  idempotente',
        ],
      ),
    ],
  ),
];

// ── Tema 1: Identificación de cadenas en ER ───────────────────────────────────

final _u4Topic1 = <TheoryCard>[
  TheoryCard(
    title: 'Lenguaje de una Expresión Regular',
    blocks: [
      const TextBlock('Para determinar si una cadena w pertenece a L(r), se evalúa la expresión regular aplicando recursivamente la semántica de cada operador.'),
      const BulletBlock(
        title: 'Estrategia para identificar cadenas:',
        items: [
          '1. Analizar la estructura de la ER (unión, concat., estrella)',
          '2. Para r+s: ¿puede w dividirse en parte de r o parte de s?',
          '3. Para r·s: ¿existe división w=xy con x∈L(r) e y∈L(s)?',
          '4. Para r*: ¿puede w escribirse como concatenación de strings de L(r)?',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Ejemplos de Identificación',
    blocks: [
      const TextBlock('Dado r = (a+b)*abb, identifiquemos qué cadenas pertenecen a L(r): cadenas sobre {a,b} que terminan en "abb".'),
      const ExampleBlock(
        title: 'Pruebas de membresía:',
        items: [
          ExItem('"abb"',    '∈ L(r): λ + abb ✓'),
          ExItem('"aabb"',   '∈ L(r): a + abb ✓'),
          ExItem('"bababb"', '∈ L(r): bab + abb ✓'),
          ExItem('"ab"',     '∉ L(r): no termina en abb ✗'),
          ExItem('"abba"',   '∉ L(r): termina en a, no abb ✗'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Equivalencia ER ↔ AFD',
    blocks: [
      const TextBlock(
        'Las expresiones regulares y los AFDs son equivalentes: describen exactamente '
        'los mismos lenguajes (los regulares). Hay algoritmos para convertir entre ellos.',
      ),
      const BulletBlock(
        title: 'Conversiones:',
        items: [
          'ER → AFN-λ: Construcción de Thompson (O(|r|) estados)',
          'AFN-λ → AFD: Construcción de subconjuntos',
          'AFD → ER: Eliminación de estados (ecuaciones de Arden)',
          'Todas las conversiones preservan el lenguaje',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Identidades Algebraicas de ER',
    blocks: [
      const TextBlock('Las expresiones regulares satisfacen leyes algebraicas análogas a las del álgebra ordinaria, lo que permite simplificarlas.'),
      const BulletBlock(
        title: 'Identidades principales:',
        items: [
          'r + s = s + r  (conmutatividad de +)',
          'r + ∅ = r  (neutro de unión)',
          'r·λ = r  (neutro de concatenación)',
          'r·∅ = ∅  (absorción)',
          'r(s+t) = rs + rt  (distributividad)',
          '(r+s)* = (r*s*)* = (r*+s*)*',
        ],
      ),
    ],
  ),
];

// ── Tema 2: Gramáticas regulares ─────────────────────────────────────────────

final _u4Topic2 = <TheoryCard>[
  TheoryCard(
    title: 'Gramáticas Regulares',
    blocks: [
      const TextBlock(
        'Una gramática regular es una gramática formal cuyas producciones tienen una '
        'forma restringida: solo pueden generar un terminal y a lo sumo un no-terminal '
        'en el lado derecho.',
      ),
      const DefinitionBlock(
        'Gramática lineal por la DERECHA:\n'
        '  A → aB  (terminal + no-terminal)\n'
        '  A → a   (solo terminal)\n'
        '  A → λ   (cadena vacía)\n\n'
        'Gramática lineal por la IZQUIERDA:\n'
        '  A → Ba  (no-terminal + terminal)',
      ),
      const TextBlock('Las gramáticas lineales por la derecha y por la izquierda son equivalentes y ambas describen exactamente los lenguajes regulares.'),
    ],
  ),
  TheoryCard(
    title: 'Conversión Gramática Regular ↔ AFD',
    blocks: [
      const TextBlock('Existe una correspondencia directa entre gramáticas regulares y AFDs. Cada no-terminal corresponde a un estado del autómata.'),
      const BulletBlock(
        title: 'Gramática → AFD (lineal por derecha):',
        items: [
          'Cada no-terminal A → un estado qₐ',
          'A → aB → transición δ(qₐ, a) = q_B',
          'A → a → transición δ(qₐ, a) = q_f (aceptación)',
          'A → λ → qₐ es estado de aceptación',
        ],
      ),
      const ExampleBlock(
        title: 'Gramática para a*b:',
        items: [
          ExItem('S → aS | b', ''),
          ExItem('S →a→ S,  S →b→ F', ''),
          ExItem('F es estado de aceptación', ''),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Ejemplos de Gramáticas Regulares',
    blocks: [
      const TextBlock('Construir gramáticas regulares para lenguajes conocidos ayuda a entender la correspondencia con autómatas y expresiones regulares.'),
      const ExampleBlock(
        title: 'Ejemplos:',
        items: [
          ExItem('L = {aⁿb | n ≥ 0}', 'S → aS | b'),
          ExItem('L = {w | |w| es par}', 'S → aA | bA | λ\nA → aS | bS'),
          ExItem('L = (ab)*', 'S → abS | λ'),
          ExItem('L = {ww^R | |w|=1}', 'S → aa | bb  ← regular!'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Jerarquía de Chomsky',
    blocks: [
      const TextBlock('Las gramáticas regulares son el nivel más restringido de la jerarquía de Chomsky, que clasifica las gramáticas formales por su poder expresivo.'),
      const BulletBlock(
        title: 'Jerarquía de Chomsky:',
        items: [
          'Tipo 0: Sin restricción → Lenguajes recursivamente enumerables',
          'Tipo 1: A → βBγ → Lenguajes sensibles al contexto',
          'Tipo 2: A → γ → Lenguajes independientes del contexto (GIC)',
          'Tipo 3: A → aB o A → a → Lenguajes regulares',
        ],
      ),
      const TextBlock('Cada nivel es estrictamente más poderoso que el siguiente. Los lenguajes regulares (Tipo 3) son los más simples y los más eficientes de reconocer.'),
    ],
  ),
];

// ── Tema 3: Lema de Bombeo ────────────────────────────────────────────────────

final _u4Topic3 = <TheoryCard>[
  TheoryCard(
    title: 'El Lema de Bombeo para Lenguajes Regulares',
    blocks: [
      const TextBlock(
        'El Lema de Bombeo es una propiedad necesaria (pero no suficiente) de los '
        'lenguajes regulares. Permite demostrar que ciertos lenguajes NO son regulares '
        'usando una prueba por contradicción.',
      ),
      const DefinitionBlock(
        'Si L es regular, ∃ n ≥ 1 (constante de bombeo) tal que:\n'
        '∀ w ∈ L con |w| ≥ n, ∃ división w = xyz donde:\n'
        '  1. |y| ≥ 1  (y no es vacía)\n'
        '  2. |xy| ≤ n  (xy es corta)\n'
        '  3. ∀ i ≥ 0: xyⁱz ∈ L  (se puede "bombear")',
      ),
    ],
  ),
  TheoryCard(
    title: 'Intuición del Lema de Bombeo',
    blocks: [
      const TextBlock(
        'La idea es que en un AFD con n estados, si una cadena tiene longitud ≥ n, '
        'el autómata debe visitar algún estado DOS VECES (por el principio del palomar). '
        'El bucle formado puede repetirse cualquier número de veces.',
      ),
      const FormulaBlock(
        label: 'Estructura de la cadena:',
        formula: 'w = xyz\nx: prefijo hasta el primer estado repetido\ny: el bucle (repetible)\nz: el sufijo restante',
      ),
      const TextBlock(
        'Si "bombeamos" y (repetimos el bucle), la cadena resultante xyⁱz sigue '
        'siendo aceptada por el AFD porque el bucle vuelve al mismo estado.',
      ),
    ],
  ),
  TheoryCard(
    title: 'Usando el Lema de Bombeo (Estrategia)',
    blocks: [
      const BulletBlock(
        title: 'Pasos para demostrar que L NO es regular:',
        items: [
          '1. Suponer que L es regular → existe n (constante de bombeo)',
          '2. Elegir una cadena w ∈ L con |w| ≥ n',
          '3. Considerar TODAS las posibles divisiones w = xyz con |xy|≤n, |y|≥1',
          '4. Para cada división, encontrar i tal que xyⁱz ∉ L',
          '5. Contradicción → L NO es regular ✓',
        ],
      ),
      const TextBlock('La clave está en elegir bien la cadena w. Una buena elección hace que sea imposible bombear sin salir del lenguaje.'),
    ],
  ),
  TheoryCard(
    title: 'Ejemplos Clásicos de No-Regularidad',
    blocks: [
      const TextBlock('Los ejemplos más clásicos son lenguajes que "cuentan" o "emparejan" símbolos, algo imposible con memoria finita.'),
      const ExampleBlock(
        title: 'L = {aⁿbⁿ | n ≥ 0} NO es regular:',
        items: [
          ExItem('Sea w = aⁿbⁿ ∈ L', '(|w| = 2n ≥ n)'),
          ExItem('Division w = xyz, |xy|≤n', '→ y = aᵏ con k ≥ 1'),
          ExItem('Bombear: xy²z', '= aⁿ⁺ᵏbⁿ  (más aes que bes)'),
          ExItem('xy²z ∉ L', '¡Contradicción! L no es regular ✓'),
        ],
      ),
      const BulletBlock(
        title: 'Otros lenguajes no regulares:',
        items: [
          '{aⁿbⁿcⁿ | n ≥ 0}  →  cuenta 3 grupos',
          '{w·wᴿ | w ∈ {a,b}*}  →  palíndromos de longitud par',
          '{1ⁿ | n es primo}  →  primos no son regulares',
        ],
      ),
    ],
  ),
];

// ═════════════════════════════════════════════════════════════════════════════
// UNIDAD 5: Gramáticas Independientes del Contexto (GIC)
// ═════════════════════════════════════════════════════════════════════════════

final _u5Topic0 = <TheoryCard>[
  TheoryCard(
    title: 'Gramáticas Independientes del Contexto',
    blocks: [
      const TextBlock(
        'Una Gramática Independiente del Contexto (GIC o CFG) es un formalismo '
        'para describir lenguajes que requieren más poder que los regulares, '
        'como lenguajes de programación y estructuras anidadas.',
      ),
      const DefinitionBlock(
        'G = (V, Σ, R, S) donde:\n'
        '  V = conjunto de no-terminales (variables)\n'
        '  Σ = terminales (símbolos del lenguaje)\n'
        '  R ⊆ V × (V∪Σ)* = reglas de producción\n'
        '  S ∈ V = símbolo inicial',
      ),
      const TextBlock('En una GIC, las producciones tienen la forma A → α donde A es un único no-terminal y α es cualquier cadena de terminales y no-terminales.'),
    ],
  ),
  TheoryCard(
    title: 'Producciones y Derivaciones',
    blocks: [
      const TextBlock(
        'Una derivación es una secuencia de pasos que reemplaza no-terminales '
        'usando las reglas de producción, comenzando desde S y terminando en '
        'una cadena de solo terminales.',
      ),
      const FormulaBlock(
        label: 'Notación de derivación:',
        formula: 'α ⇒ β  (un paso: reemplazar un no-terminal)\nα ⇒* β  (cero o más pasos)\nα ⇒+ β  (uno o más pasos)',
      ),
      const ExampleBlock(
        title: 'Gramática para {aⁿbⁿ}: S → aSb | λ',
        items: [
          ExItem('S ⇒ aSb', '⇒ aaSbb ⇒ aaλbb = aabb'),
          ExItem('S ⇒* aabb', '(cadena generada)'),
          ExItem('L(G)', '= {aⁿbⁿ | n ≥ 0}'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Derivación más a la Izquierda y Derecha',
    blocks: [
      const TextBlock('En cada paso de derivación, debemos elegir qué no-terminal reemplazar. Las derivaciones canónicas siempre eligen el más a la izquierda (o derecha).'),
      const DefinitionBlock(
        'Derivación más a la IZQUIERDA (leftmost): en cada paso se reemplaza el no-terminal MÁS A LA IZQUIERDA.\n\n'
        'Derivación más a la DERECHA (rightmost): en cada paso se reemplaza el no-terminal MÁS A LA DERECHA.',
      ),
      const TextBlock('Estas derivaciones canónicas son importantes porque corresponden a los análisis sintácticos descendente (leftmost) y ascendente (rightmost) usados en compiladores.'),
    ],
  ),
  TheoryCard(
    title: 'Lenguaje Generado por una GIC',
    blocks: [
      const TextBlock('El lenguaje de una GIC G es el conjunto de todas las cadenas terminales derivables desde S. Los lenguajes generados por GICs se llaman lenguajes independientes del contexto (LIC).'),
      const FormulaBlock(label: 'Lenguaje de la gramática:', formula: 'L(G) = {w ∈ Σ* | S ⇒* w}'),
      const ExampleBlock(
        title: 'Ejemplos de LICs:',
        items: [
          ExItem('{aⁿbⁿ | n ≥ 0}', 'S → aSb | λ'),
          ExItem('Expresiones aritméticas', 'E → E+E | E*E | (E) | id'),
          ExItem('Palíndromos', 'S → aSa | bSb | a | b | λ'),
          ExItem('Todo lenguaje regular', '(es un caso especial)'),
        ],
      ),
    ],
  ),
];

final _u5Topic1 = <TheoryCard>[
  TheoryCard(
    title: 'Árboles de Derivación (Parse Trees)',
    blocks: [
      const TextBlock(
        'Un árbol de derivación (o árbol sintáctico) representa visualmente '
        'el proceso de derivación de una gramática. La raíz es S, los nodos '
        'internos son no-terminales y las hojas son terminales.',
      ),
      const BulletBlock(
        title: 'Propiedades del árbol de derivación:',
        items: [
          'La raíz está etiquetada con S',
          'Cada nodo interno tiene etiqueta en V',
          'Si A tiene hijos X₁…Xₙ → A → X₁…Xₙ ∈ R',
          'Las hojas son terminales o λ',
          'La concatenación de hojas = cadena generada',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Ambigüedad en GICs',
    blocks: [
      const TextBlock(
        'Una gramática es ambigua si existe alguna cadena w ∈ L(G) que tiene '
        'MÁS DE UN árbol de derivación distinto (o equivalentemente, más de una '
        'derivación más-a-la-izquierda).',
      ),
      const ExampleBlock(
        title: 'Gramática ambigua: E → E+E | E*E | id',
        items: [
          ExItem('"id+id*id"', 'Árbol 1: (id+id)*id'),
          ExItem('"id+id*id"', 'Árbol 2: id+(id*id)'),
          ExItem('Problema', '¿cuál operador tiene precedencia?'),
          ExItem('Solución', 'Usar gramática no ambigua'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Eliminación de Ambigüedad',
    blocks: [
      const TextBlock(
        'Para lenguajes de programación, la ambigüedad es problemática porque '
        'el compilador no sabría cómo interpretar el código. Se elimina usando '
        'gramáticas equivalentes no ambiguas que encodifican la precedencia.',
      ),
      const ExampleBlock(
        title: 'Gramática no ambigua para expresiones:',
        items: [
          ExItem('E → E+T | T', '(+ tiene menor precedencia)'),
          ExItem('T → T*F | F', '(* tiene mayor precedencia)'),
          ExItem('F → (E) | id', '(factor)'),
          ExItem('"id+id*id"', 'único árbol: id+(id*id) ✓'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Lenguajes Intrínsecamente Ambiguos',
    blocks: [
      const TextBlock(
        'Algunos lenguajes independientes del contexto son intrínsecamente ambiguos: '
        'no existe ninguna gramática no ambigua que los genere. Este es un resultado '
        'teórico profundo.',
      ),
      const ExampleBlock(
        title: 'Ejemplo intrínsecamente ambiguo:',
        items: [
          ExItem('L = {aⁱbʲcᵏ | i=j} ∪ {aⁱbʲcᵏ | j=k}', ''),
          ExItem('Toda cadena con i=j=k', 'tiene dos derivaciones'),
          ExItem('No existe GIC no ambigua', 'para este L'),
        ],
      ),
      const TextBlock('Verificar si una GIC es ambigua es un problema indecidible. Sin embargo, muchas gramáticas prácticas pueden ser desambiguadas.'),
    ],
  ),
];

final _u5Topic2 = <TheoryCard>[
  TheoryCard(
    title: 'Notación BNF',
    blocks: [
      const TextBlock(
        'La Forma de Backus-Naur (BNF) es una notación para gramáticas IC usada '
        'ampliamente en la especificación de lenguajes de programación. '
        'Usa ::= para las producciones y | para alternativas.',
      ),
      const ExampleBlock(
        title: 'BNF para expresiones aritméticas:',
        items: [
          ExItem('<expr>', '::= <expr> + <term> | <term>'),
          ExItem('<term>', '::= <term> * <factor> | <factor>'),
          ExItem('<factor>', '::= (<expr>) | número'),
          ExItem('EBNF agrega', '[ ] para opcional, { } para repetición'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Forma Normal de Chomsky (FNC)',
    blocks: [
      const TextBlock(
        'Una GIC está en Forma Normal de Chomsky si todas sus producciones '
        'tienen la forma A → BC (dos no-terminales) o A → a (un terminal). '
        'Toda GIC puede convertirse a FNC.',
      ),
      const BulletBlock(
        title: 'Pasos de conversión a FNC:',
        items: [
          '1. Eliminar λ-producciones (A → λ, excepto S → λ si λ ∈ L)',
          '2. Eliminar producciones unitarias (A → B)',
          '3. Convertir producciones largas: A → BCD → A → BE, E → CD',
          '4. Convertir producciones mixtas: A → aB → A → CaB, Ca → a',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Forma Normal de Greibach (FNG)',
    blocks: [
      const TextBlock(
        'Una GIC está en Forma Normal de Greibach si todas sus producciones '
        'tienen la forma A → aα donde a ∈ Σ y α ∈ V*. '
        'Cada producción genera exactamente un terminal al inicio.',
      ),
      const DefinitionBlock(
        'En FNG:\n'
        '  A → a  (solo un terminal)\n'
        '  A → aB₁B₂…Bₖ  (terminal seguido de no-terminales)',
      ),
      const BulletBlock(
        title: 'Ventajas de la FNG:',
        items: [
          'Cada paso de derivación consume exactamente un terminal',
          'Una derivación de w tiene exactamente |w| pasos',
          'Facilita la construcción de APDs',
          'Elimina la recursión izquierda',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Importancia de las Formas Normales',
    blocks: [
      const TextBlock('Las formas normales simplifican las demostraciones y los algoritmos sobre GICs. Son herramientas teóricas fundamentales.'),
      const BulletBlock(
        title: 'Usos principales:',
        items: [
          'FNC: base del algoritmo CYK (parsing en O(n³))',
          'FNC: simplifica el Lema de Bombeo para LICs',
          'FNG: construcción directa de APDs desde GICs',
          'Ambas: demostrar propiedades de closure',
        ],
      ),
      const TextBlock('El algoritmo CYK (Cocke-Younger-Kasami) usa FNC para decidir si w ∈ L(G) en tiempo O(n³|G|), donde n = |w|. Es el algoritmo de parsing más eficiente en el caso general.'),
    ],
  ),
];

final _u5Topic3 = <TheoryCard>[
  TheoryCard(
    title: 'Estrategias para Construir GICs',
    blocks: [
      const TextBlock('Diseñar una GIC requiere identificar la estructura recursiva del lenguaje. A diferencia de los AFDs, las GICs pueden "contar" y "emparejar" símbolos.'),
      const BulletBlock(
        title: 'Estrategias generales:',
        items: [
          'Emparejamiento: A → xAy | λ  (añadir x e y en cada paso)',
          'Concatenación: A → BC  (parte izquierda + parte derecha)',
          'Alternativa: A → α | β  (dos casos del lenguaje)',
          'Copia: difícil con GIC — requiere APD con pila',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Gramáticas para Palíndromos',
    blocks: [
      const TextBlock('Los palíndromos son cadenas que se leen igual de izquierda a derecha y de derecha a izquierda. Su estructura recursiva es perfecta para una GIC.'),
      const ExampleBlock(
        title: 'GIC para palíndromos sobre {a, b}:',
        items: [
          ExItem('S → aSa | bSb | a | b | λ', ''),
          ExItem('"abba"', 'S⇒aSa⇒abSba⇒abba ✓'),
          ExItem('"aba"',  'S⇒aSa⇒aba ✓'),
          ExItem('"abab"', 'No es palíndromo, no derivable'),
        ],
      ),
      const TextBlock('El lenguaje de palíndromos no es regular (el Lema de Bombeo lo demuestra), pero sí es independiente del contexto.'),
    ],
  ),
  TheoryCard(
    title: 'Gramáticas para Lenguajes Balanceados',
    blocks: [
      const TextBlock('Los lenguajes con estructuras balanceadas (paréntesis, bloques) son naturalmente independientes del contexto y aparecen en todos los lenguajes de programación.'),
      const ExampleBlock(
        title: 'GIC para paréntesis balanceados:',
        items: [
          ExItem('S → (S) | SS | λ', ''),
          ExItem('"(()())"', 'S⇒(S)⇒(SS)⇒((S)(S))⇒(()()) ✓'),
          ExItem('"(()"', 'No derivable (desequilibrado) ✗'),
          ExItem('Alternativa', 'S → (S)S | λ  (sin ambigüedad)'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'GICs en Lenguajes de Programación',
    blocks: [
      const TextBlock('Casi todos los lenguajes de programación modernos son esencialmente independientes del contexto. Las GICs (en forma BNF) definen su sintaxis oficial.'),
      const BulletBlock(
        title: 'Construcciones que requieren GICs:',
        items: [
          'Expresiones anidadas: a+(b*(c+d))',
          'Bloques begin…end anidados',
          'if-then-else anidados',
          'Definiciones recursivas de funciones',
          'Tipos de datos recursivos (listas, árboles)',
        ],
      ),
      const TextBlock('Los compiladores usan parsers (analizadores sintácticos) basados en GICs para construir el árbol de sintaxis abstracta (AST) de un programa fuente.'),
    ],
  ),
];

// ═════════════════════════════════════════════════════════════════════════════
// UNIDAD 6: Autómatas con Pila (APD)
// ═════════════════════════════════════════════════════════════════════════════

final _u6Topic0 = <TheoryCard>[
  TheoryCard(
    title: 'El Autómata con Pila (APD)',
    blocks: [
      const TextBlock(
        'Un Autómata con Pila (APD o PDA) es un AFN extendido con una pila (stack) '
        'de capacidad ilimitada. Esto le permite "contar" y "recordar" información '
        'que un AFD no puede, reconociendo todos los lenguajes independientes del contexto.',
      ),
      const DefinitionBlock(
        'P = (Q, Σ, Γ, δ, q₀, Z₀, F) donde:\n'
        '  Q = estados\n'
        '  Σ = alfabeto de entrada\n'
        '  Γ = alfabeto de pila\n'
        '  δ: Q×(Σ∪{λ})×Γ → 𝒫(Q×Γ*) = función de transición\n'
        '  q₀ = estado inicial\n'
        '  Z₀ ∈ Γ = símbolo inicial de pila\n'
        '  F ⊆ Q = estados de aceptación',
      ),
    ],
  ),
  TheoryCard(
    title: 'El Alfabeto de Pila Γ',
    blocks: [
      const TextBlock(
        'El alfabeto de pila Γ puede ser diferente al alfabeto de entrada Σ. '
        'Generalmente Σ ⊆ Γ, y se añade el símbolo Z₀ como marcador de fondo de pila.',
      ),
      const BulletBlock(
        title: 'Operaciones sobre la pila:',
        items: [
          'Push: apilar un símbolo en la cima',
          'Pop: desapilar el símbolo en la cima',
          'Replace: desapilar y apilar uno o más símbolos',
          'Peek: solo leer la cima sin modificarla',
        ],
      ),
      const ExampleBlock(
        title: 'Transición δ(q, a, A) = {(p, BC)}:',
        items: [
          ExItem('Estado q', 'lee símbolo a de la entrada'),
          ExItem('Cima de pila A', 'se desapila'),
          ExItem('Se apila BC', 'B queda en cima, C debajo'),
          ExItem('Nuevo estado', 'p'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Configuraciones y Cómputo',
    blocks: [
      const TextBlock('Una configuración del APD describe su estado completo: estado actual, entrada restante y contenido de la pila.'),
      const FormulaBlock(
        label: 'Configuración:',
        formula: '(q, w, γ)  donde:\n  q = estado actual\n  w = entrada restante\n  γ = contenido de pila (cima a izquierda)',
      ),
      const TextBlock('El cómputo es una secuencia de configuraciones. El APD puede leer un símbolo de entrada O hacer una λ-transición sin consumir entrada.'),
    ],
  ),
  TheoryCard(
    title: 'No-Determinismo en el APD',
    blocks: [
      const TextBlock('Los APDs son fundamentalmente NO deterministas. Un APD determinista (APDD) es más restrictivo y no puede reconocer todos los LICs.'),
      const BulletBlock(
        title: 'APDD vs APD:',
        items: [
          'APDD: en cada configuración, a lo sumo una transición posible',
          'APD: puede tener múltiples transiciones posibles',
          'Los APDDs reconocen los lenguajes LR(k) (lenguajes de programación)',
          'Los APDs reconocen todos los LICs',
        ],
      ),
      const TextBlock('En la práctica, los lenguajes de programación se diseñan para ser reconocibles por APDDs (lenguajes deterministas), lo que permite parsers más eficientes.'),
    ],
  ),
];

final _u6Topic1 = <TheoryCard>[
  TheoryCard(
    title: 'Aceptación por Estado Final',
    blocks: [
      const TextBlock(
        'En el modo de aceptación por estado final, el APD acepta una cadena '
        'si, al agotar toda la entrada, se encuentra en un estado de aceptación '
        '(sin importar el contenido de la pila).',
      ),
      const FormulaBlock(
        label: 'Lenguaje aceptado por estado final:',
        formula: 'L(P) = {w | (q₀, w, Z₀) ⊢* (q, λ, γ) con q ∈ F}',
      ),
      const TextBlock('Este modo es análogo a la aceptación en AFDs. Los estados de aceptación determinan cuándo una cadena es válida, independientemente de lo que quede en la pila.'),
    ],
  ),
  TheoryCard(
    title: 'Aceptación por Pila Vacía',
    blocks: [
      const TextBlock(
        'En el modo de aceptación por pila vacía, el APD acepta una cadena si, '
        'al agotar toda la entrada, la pila queda completamente vacía '
        '(sin importar el estado actual).',
      ),
      const FormulaBlock(
        label: 'Lenguaje aceptado por pila vacía:',
        formula: 'N(P) = {w | (q₀, w, Z₀) ⊢* (q, λ, λ)}',
      ),
      const TextBlock('Este modo es más natural para muchos diseños. La pila vacía indica que toda la estructura ha sido verificada y no queda nada pendiente de "cerrar".'),
    ],
  ),
  TheoryCard(
    title: 'Equivalencia entre Ambos Modos',
    blocks: [
      const TextBlock('Los dos modos de aceptación son equivalentes: para cualquier APD que acepte por estado final, existe un APD equivalente que acepta por pila vacía, y viceversa.'),
      const BulletBlock(
        title: 'Conversión Estado Final → Pila Vacía:',
        items: [
          '1. Agregar símbolo especial X₀ al fondo de pila',
          '2. Desde estados de aceptación, vaciar la pila con λ-transiciones',
          '3. El nuevo APD acepta cuando la pila (con X₀) queda vacía',
        ],
      ),
      const TextBlock('La equivalencia garantiza que podemos diseñar APDs usando cualquier modo y luego convertir si es necesario.'),
    ],
  ),
  TheoryCard(
    title: 'Comparación de Modos en la Práctica',
    blocks: [
      const TextBlock('Elegir el modo de aceptación adecuado simplifica el diseño del APD. Cada modo es más natural según el tipo de lenguaje.'),
      const ExampleBlock(
        title: 'Cuándo usar cada modo:',
        items: [
          ExItem('Pila vacía', 'natural para emparejamiento (brackets, aⁿbⁿ)'),
          ExItem('Estado final', 'natural para reconocimiento con condición final'),
          ExItem('{aⁿbⁿ}',     'más fácil con pila vacía'),
          ExItem('if-then-else', 'más fácil con estado final'),
        ],
      ),
    ],
  ),
];

final _u6Topic2 = <TheoryCard>[
  TheoryCard(
    title: 'APD para {0ⁿ1ⁿ | n ≥ 1}',
    blocks: [
      const TextBlock('El lenguaje {0ⁿ1ⁿ} es el ejemplo clásico de un LIC no regular. El APD lo reconoce usando la pila para contar los ceros y verificar que hay igual número de unos.'),
      const BulletBlock(
        title: 'Estrategia:',
        items: [
          'Fase 1: por cada 0 leído, apilar un 0',
          'Fase 2: por cada 1 leído, desapilar un 0',
          'Aceptar si la pila queda vacía al final de la entrada',
          'Rechazar si la pila es vacía pero quedan 1s, o viceversa',
        ],
      ),
      const ExampleBlock(
        title: 'Traza para "0011":',
        items: [
          ExItem('Lee 0', '→ apilar 0: pila = [0, Z₀]'),
          ExItem('Lee 0', '→ apilar 0: pila = [0, 0, Z₀]'),
          ExItem('Lee 1', '→ desapilar: pila = [0, Z₀]'),
          ExItem('Lee 1', '→ desapilar: pila = [Z₀] → ACEPTA'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'APD para Palíndromos',
    blocks: [
      const TextBlock('Reconocer palíndromos requiere un APD no determinista: el autómata debe "adivinar" el punto medio de la cadena.'),
      const BulletBlock(
        title: 'Estrategia para {wwᴿ | w ∈ {a,b}*}:',
        items: [
          'Fase 1: apilar cada símbolo leído',
          'Punto medio: λ-transición al modo de verificación (no-det.)',
          'Fase 2: para cada símbolo leído, verificar que coincida con la cima',
          'Aceptar si la pila queda con Z₀ al terminar la entrada',
        ],
      ),
      const TextBlock('Para palíndromos de longitud impar (waw^R), el no-determinismo adivina tanto el punto medio como cuándo empieza la segunda mitad.'),
    ],
  ),
  TheoryCard(
    title: 'APD para Expresiones Aritméticas',
    blocks: [
      const TextBlock('El APD puede reconocer expresiones aritméticas balanceadas usando la pila para manejar la anidación de paréntesis y la estructura de la gramática.'),
      const ExampleBlock(
        title: 'APD para paréntesis balanceados:',
        items: [
          ExItem('Lee (', '→ apilar ('),
          ExItem('Lee )', '→ verificar cima = (, desapilar'),
          ExItem('Pila vacía al final', '→ ACEPTA'),
          ExItem('"(()())"', 'acepta  ✓'),
          ExItem('"(()"',    'rechaza (pila no vacía al final) ✗'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'APD No Determinista vs Determinista',
    blocks: [
      const TextBlock('El no-determinismo en los APDs es esencial para reconocer ciertos LICs. Los APDs deterministas (APDDs) reconocen un subconjunto estricto.'),
      const BulletBlock(
        title: 'Lenguajes que requieren no-determinismo:',
        items: [
          '{wwᴿ | w ∈ Σ*}  →  no reconocible por APDD',
          '{w | w es palíndromo}  →  no reconocible por APDD',
          '{aⁿbⁿ | n≥0}  →  sí reconocible por APDD',
          'Lenguajes de programación  →  siempre APDDs (por eficiencia)',
        ],
      ),
    ],
  ),
];

final _u6Topic3 = <TheoryCard>[
  TheoryCard(
    title: 'Teorema de Equivalencia APD ↔ GIC',
    blocks: [
      const TextBlock(
        'El resultado central de la teoría de LICs establece la equivalencia '
        'completa entre APDs y GICs: un lenguaje es independiente del contexto '
        'si y solo si es aceptado por algún APD.',
      ),
      const DefinitionBlock(
        'Teorema: L es un LIC ↔ L = L(P) para algún APD P\n\n'
        'Demostración en dos partes:\n'
        '  (→) GIC → APD: construcción directa\n'
        '  (←) APD → GIC: construcción más compleja',
      ),
    ],
  ),
  TheoryCard(
    title: 'GIC → APD (Construcción)',
    blocks: [
      const TextBlock('Dada una GIC G en FNG, se construye un APD con UN SOLO ESTADO que simula las derivaciones de G usando la pila.'),
      const BulletBlock(
        title: 'Construcción del APD (modo pila vacía):',
        items: [
          'Estado único: q',
          'Si cima = A (no-terminal) y A → aα es producción:',
          '  δ(q, a, A) = (q, α)  →  consumir a y expandir',
          'Si cima = a (terminal):',
          '  δ(q, a, a) = (q, λ)  →  verificar símbolo',
          'Aceptar cuando pila vacía',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'APD → GIC (Construcción)',
    blocks: [
      const TextBlock('La construcción inversa (APD → GIC) es más elaborada. Se crea una variable [p,A,q] para cada par de estados p,q y símbolo de pila A.'),
      const TextBlock('La variable [p,A,q] genera todas las cadenas que, al leerse, llevan al APD del estado p al estado q vaciando exactamente el símbolo A de la pila. La gramática resultante puede ser grande pero es correcta.'),
      const ExampleBlock(
        title: 'Estructura de las producciones:',
        items: [
          ExItem('[p,A,q] →', 'cadenas que llevan p→q vaciando A'),
          ExItem('S → [q₀,Z₀,q]', 'para cada estado q'),
          ExItem('Tamaño', '|Q|² × |Γ| producciones'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Propiedades de Cerradura de los LICs',
    blocks: [
      const TextBlock('A diferencia de los lenguajes regulares, los LICs NO son cerrados bajo todas las operaciones de conjunto. Esto los distingue de la clase regular.'),
      const BulletBlock(
        title: 'Propiedades de los LICs:',
        items: [
          'Unión L₁ ∪ L₂: CERRADO ✓',
          'Concatenación L₁·L₂: CERRADO ✓',
          'Clausura de Kleene L*: CERRADO ✓',
          'Intersección L₁ ∩ L₂: NO CERRADO ✗',
          'Complemento L̄: NO CERRADO ✗',
          'Intersección con regular: CERRADO ✓',
        ],
      ),
    ],
  ),
];

// ═════════════════════════════════════════════════════════════════════════════
// UNIDAD 7: Máquinas de Turing (MT)
// ═════════════════════════════════════════════════════════════════════════════

final _u7Topic0 = <TheoryCard>[
  TheoryCard(
    title: 'El Modelo de la Máquina de Turing',
    blocks: [
      const TextBlock(
        'La Máquina de Turing (MT), propuesta por Alan Turing en 1936, es el '
        'modelo computacional más poderoso que conocemos. Captura la noción de '
        '"algoritmo" y define los límites de lo computable.',
      ),
      const BulletBlock(
        title: 'Componentes físicos del modelo:',
        items: [
          'Cinta infinita: dividida en celdas, cada una con un símbolo',
          'Cabeza lectora-escritora: lee y escribe en la celda actual',
          'Unidad de control: determina la acción según estado y símbolo',
          'La cinta es infinita en AMBAS direcciones (o solo a la derecha)',
        ],
      ),
      const TextBlock('A diferencia de los AFDs y APDs, la MT puede ESCRIBIR en la cinta y mover la cabeza en ambas direcciones. Esto le da poder computacional completo.'),
    ],
  ),
  TheoryCard(
    title: 'Definición Formal de la MT',
    blocks: [
      const DefinitionBlock(
        'M = (Q, Σ, Γ, δ, q₀, B, F) donde:\n'
        '  Q = conjunto finito de estados\n'
        '  Σ = alfabeto de entrada (Σ ⊆ Γ)\n'
        '  Γ = alfabeto de cinta (Γ ⊃ Σ)\n'
        '  δ: Q×Γ → Q×Γ×{L,R} = función de transición\n'
        '  q₀ = estado inicial\n'
        '  B ∈ Γ\\Σ = símbolo blanco (blank)\n'
        '  F ⊆ Q = estados de aceptación',
      ),
      const TextBlock('La función de transición δ(q, a) = (p, b, D) significa: en estado q, leyendo a, escribir b, ir al estado p y mover la cabeza en dirección D (L=izquierda, R=derecha).'),
    ],
  ),
  TheoryCard(
    title: 'La Cinta Infinita',
    blocks: [
      const TextBlock(
        'La cinta es potencialmente infinita: puede extenderse tanto como sea necesario. '
        'Inicialmente contiene la cadena de entrada en las primeras celdas y símbolo '
        'blanco B en todas las demás.',
      ),
      const ExampleBlock(
        title: 'Cinta inicial para entrada "0101":',
        items: [
          ExItem('Celdas', '…|B|B|0|1|0|1|B|B|B|…'),
          ExItem('Cabeza', 'apunta al primer 0'),
          ExItem('Estado', 'q₀ (inicial)'),
          ExItem('Blanco B', 'representa celda vacía'),
        ],
      ),
      const TextBlock('La MT puede usar celdas a la izquierda de la entrada inicial como espacio de trabajo temporal — algo que los APDs no pueden hacer.'),
    ],
  ),
  TheoryCard(
    title: 'Aceptación y Rechazo',
    blocks: [
      const TextBlock('Una MT acepta una cadena si eventualmente alcanza un estado de aceptación. Puede rechazar de dos formas: llegar a un estado de rechazo, o entrar en un bucle infinito.'),
      const BulletBlock(
        title: 'Tres posibles comportamientos:',
        items: [
          'ACEPTA: alcanza q ∈ F → w ∈ L(M)',
          'RECHAZA: alcanza estado de rechazo → w ∉ L(M)',
          'BUCLE: nunca para → comportamiento indefinido',
        ],
      ),
      const TextBlock('Esta tercera posibilidad (bucle) es la fuente de los problemas de indecidibilidad. Una MT que siempre para (acepta o rechaza) se llama "decididor".'),
    ],
  ),
];

final _u7Topic1 = <TheoryCard>[
  TheoryCard(
    title: 'Función de Transición Parcial',
    blocks: [
      const TextBlock(
        'La función de transición de una MT puede ser PARCIAL: no necesita estar '
        'definida para todas las combinaciones de estado y símbolo. Si δ(q,a) '
        'no está definida, la MT se detiene inmediatamente (rechaza implícitamente).',
      ),
      const FormulaBlock(
        label: 'Función de transición:',
        formula: 'δ: Q×Γ → Q×Γ×{L,R}\n(parcial: no definida para todos los pares)',
      ),
      const TextBlock('Una MT con función de transición parcial es equivalente a una con función total (simplemente se agrega un estado trampa de rechazo para los casos indefinidos).'),
    ],
  ),
  TheoryCard(
    title: 'Configuraciones y Cómputo',
    blocks: [
      const TextBlock('Una configuración de la MT captura su estado completo en un instante: el estado actual, el contenido de la cinta y la posición de la cabeza.'),
      const FormulaBlock(
        label: 'Notación de configuración:',
        formula: 'αqβ\ndonde α = contenido a la izquierda de la cabeza\n      q = estado actual\n      β = contenido desde la cabeza en adelante',
      ),
      const ExampleBlock(
        title: 'Ejemplo:',
        items: [
          ExItem('01q₁1B', 'Cabeza en el 2do 1, estado q₁'),
          ExItem('Transición δ(q₁,1)=(q₂,0,R)', 'Escribir 0, mover der., ir q₂'),
          ExItem('010q₂B', 'Nueva configuración'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Relación de Paso ⊢',
    blocks: [
      const TextBlock('La relación de paso ⊢ describe cómo una configuración se transforma en otra mediante la aplicación de una transición.'),
      const FormulaBlock(
        label: 'Pasos de cómputo:',
        formula: 'C₁ ⊢ C₂  (un paso)\nC₁ ⊢* C₂  (cero o más pasos)\nC₁ ⊢+ C₂  (uno o más pasos)',
      ),
      const TextBlock('El lenguaje aceptado por M es L(M) = {w | q₀w ⊢* αqf β, qf ∈ F}. El cómputo puede tener cualquier número de pasos (incluso infinito en el caso de bucle).'),
    ],
  ),
  TheoryCard(
    title: 'MT vs Modelos Anteriores',
    blocks: [
      const TextBlock('La MT es estrictamente más poderosa que todos los modelos anteriores. Cada modelo puede ser simulado por una MT, pero la MT puede hacer cosas que los otros no.'),
      const BulletBlock(
        title: 'Jerarquía de poder computacional:',
        items: [
          'AFD ⊂ APD ⊂ MT  (power estrictamente creciente)',
          'AFD reconoce lenguajes regulares',
          'APD reconoce lenguajes independientes del contexto',
          'MT reconoce lenguajes recursivamente enumerables',
          'Existen lenguajes que ninguna MT puede reconocer',
        ],
      ),
    ],
  ),
];

final _u7Topic2 = <TheoryCard>[
  TheoryCard(
    title: 'MT para Funciones Aritméticas',
    blocks: [
      const TextBlock('Las MTs pueden calcular funciones, no solo reconocer lenguajes. En este caso, la salida queda escrita en la cinta cuando la MT acepta.'),
      const ExampleBlock(
        title: 'MT para sumar en unario (m + n):',
        items: [
          ExItem('Entrada', '"1ᵐ 0 1ⁿ"  (m unos, separador, n unos)'),
          ExItem('Estrategia', 'convertir el 0 en 1 y borrar el último 1'),
          ExItem('Resultado', '"1ᵐ⁺ⁿ" en la cinta'),
          ExItem('Pasos', 'O(m+n) transiciones'),
        ],
      ),
      const TextBlock('La representación unaria (palitos) es simple de manipular con una MT, aunque no es la más eficiente. Las MTs pueden trabajar también en representación binaria.'),
    ],
  ),
  TheoryCard(
    title: 'MT para Reconocimiento de {aⁿbⁿcⁿ}',
    blocks: [
      const TextBlock('El lenguaje {aⁿbⁿcⁿ} no es independiente del contexto, pero sí es reconocible por una MT. Esto demuestra el poder adicional de la MT.'),
      const BulletBlock(
        title: 'Estrategia:',
        items: [
          '1. Marcar una a, una b y una c (recorridos repetidos)',
          '2. En cada pasada: buscar la primera a sin marcar, marcarla',
          '3. Buscar la primera b sin marcar, marcarla',
          '4. Buscar la primera c sin marcar, marcarla',
          '5. Repetir hasta que todas estén marcadas',
          '6. Verificar que no queden letras sin marcar',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'MT como Modelo de Computadora',
    blocks: [
      const TextBlock(
        'La Tesis de Church-Turing afirma que todo lo que puede computarse con '
        'algún procedimiento efectivo puede computarse con una MT. Es una tesis '
        'filosófica (no un teorema), pero es universalmente aceptada.',
      ),
      const BulletBlock(
        title: 'Implicaciones prácticas:',
        items: [
          'Todo algoritmo puede implementarse como una MT',
          'Python, C, Java → todos equivalentes a una MT',
          'La complejidad puede diferir, pero el poder no',
          'Si no hay MT para f, entonces f no es computable',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Técnicas de Diseño de MTs',
    blocks: [
      const TextBlock('Diseñar MTs directamente es tedioso. En la práctica, se usan abstracciones de alto nivel que se sabe pueden simularse con MTs.'),
      const BulletBlock(
        title: 'Técnicas de diseño:',
        items: [
          'Marcado de símbolos: usar símbolos especiales Ã, B̃, etc.',
          'Multiple pasadas: recorrer la cinta varias veces',
          'Cómputo por etapas: usar marcadores de fase',
          'Subrutinas: componer MTs más simples',
          'Descripción de alto nivel: "la MT hace X luego Y"',
        ],
      ),
    ],
  ),
];

final _u7Topic3 = <TheoryCard>[
  TheoryCard(
    title: 'Variantes de la MT: MT Multicinta',
    blocks: [
      const TextBlock(
        'Una MT multicinta tiene k cintas con cabezas independientes. En cada paso, '
        'lee un símbolo de cada cinta, escribe en cada una y mueve cada cabeza '
        'independientemente. Es más cómoda de programar pero no más poderosa.',
      ),
      const TextBlock('Toda MT multicinta puede simularse por una MT de una sola cinta. La simulación codifica las k cintas en una sola usando separadores, con un overhead polinomial en tiempo.'),
      const ExampleBlock(
        title: 'Ventajas prácticas de multicinta:',
        items: [
          ExItem('Cinta 1', 'entrada (solo lectura)'),
          ExItem('Cinta 2', 'espacio de trabajo'),
          ExItem('Cinta 3', 'salida'),
          ExItem('Diseño', 'más limpio y modular'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'MT No Determinista (MTND)',
    blocks: [
      const TextBlock(
        'Una MT no determinista puede tener múltiples transiciones posibles para cada '
        'configuración. Acepta si ALGÚN camino de cómputo lleva a aceptación. '
        'Es equivalente en poder a la MT determinista.',
      ),
      const TextBlock('La equivalencia se demuestra simulando la MTND con una MT determinista de 3 cintas que explora todos los caminos posibles en orden BFS (anchura primero). El tiempo puede aumentar exponencialmente, pero la aceptación se preserva.'),
      const BulletBlock(
        title: 'MTNDs y complejidad:',
        items: [
          'En tiempo: NTIME(t(n)) vs DTIME(2^{O(t(n))})',
          'Para decidibilidad: exactamente equivalentes',
          'P vs NP: pregunta sobre el gap de complejidad',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Máquina de Turing Universal (MTU)',
    blocks: [
      const TextBlock(
        'Una MTU es una MT que puede simular cualquier otra MT M al recibir como '
        'entrada la descripición codificada de M y su entrada w. La MTU simula '
        'el cómputo de M(w) produciendo el mismo resultado.',
      ),
      const FormulaBlock(
        label: 'Función de la MTU:',
        formula: 'U(⟨M⟩, w) = M(w)\n(donde ⟨M⟩ es la codificación de M)',
      ),
      const TextBlock('La MTU es la base teórica de las computadoras de programa almacenado: el programa (M) y los datos (w) están en la misma memoria. Turing la ideó en 1936.'),
    ],
  ),
  TheoryCard(
    title: 'Equivalencias de Modelos Computacionales',
    blocks: [
      const TextBlock('Sorprendentemente, modelos muy diferentes resultan ser computacionalmente equivalentes a la MT. Esto refuerza la validez de la Tesis de Church-Turing.'),
      const BulletBlock(
        title: 'Modelos equivalentes a la MT:',
        items: [
          'MT multicinta, MT multidimensional',
          'MT no determinista',
          'Funciones recursivas de Gödel',
          'Cálculo lambda de Church',
          'Máquinas de registro (RAM)',
          'Lenguajes de programación reales (Python, C, etc.)',
        ],
      ),
      const TextBlock('Todos estos modelos computan exactamente el mismo conjunto de funciones. Ningún modelo conocido puede hacer más que una MT, lo que sugiere que la MT es el límite natural de lo computable.'),
    ],
  ),
];

// ═════════════════════════════════════════════════════════════════════════════
// UNIDAD 8: Decidibilidad y Computabilidad
// ═════════════════════════════════════════════════════════════════════════════

final _u8Topic0 = <TheoryCard>[
  TheoryCard(
    title: 'Lenguajes Decidibles',
    blocks: [
      const TextBlock(
        'Un lenguaje L es DECIDIBLE (o recursivo) si existe una MT que siempre para '
        '(en tiempo finito) y acepta exactamente las cadenas de L. Esta MT nunca '
        'entra en bucle infinito.',
      ),
      const DefinitionBlock(
        'L es decidible ↔ existe una MT M tal que:\n'
        '  • Si w ∈ L: M(w) ACEPTA\n'
        '  • Si w ∉ L: M(w) RECHAZA\n'
        'M se llama "decididor" para L',
      ),
      const BulletBlock(
        title: 'Ejemplos de lenguajes decidibles:',
        items: [
          'Todo lenguaje regular (AFD siempre para)',
          'Todo lenguaje independiente del contexto',
          '{⟨G,w⟩ | G es GIC y w ∈ L(G)}',
          'Lenguajes de programación compilables correctamente',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Lenguajes Turing-Reconocibles',
    blocks: [
      const TextBlock(
        'Un lenguaje L es Turing-reconocible (o recursivamente enumerable) si existe '
        'una MT que acepta todas las cadenas de L, pero puede entrar en bucle '
        'para cadenas que no están en L.',
      ),
      const DefinitionBlock(
        'L es Turing-reconocible ↔ existe una MT M tal que:\n'
        '  • Si w ∈ L: M(w) ACEPTA\n'
        '  • Si w ∉ L: M(w) RECHAZA o hace BUCLE\n'
        '(No es un decididor: puede no parar)',
      ),
      const TextBlock('Todo lenguaje decidible es también Turing-reconocible (pero no viceversa). La diferencia es si la MT garantiza pararse siempre.'),
    ],
  ),
  TheoryCard(
    title: 'Jerarquía de Lenguajes',
    blocks: [
      const TextBlock('Los lenguajes se clasifican por el tipo de máquina (o gramática) necesaria para reconocerlos. La jerarquía es estricta en cada nivel.'),
      const BulletBlock(
        title: 'Jerarquía de Chomsky completa:',
        items: [
          'Regulares ⊂ LIC ⊂ Sensitivos al Contexto ⊂ Decidibles ⊂ T-Reconocibles',
          'Regulares: AFD / Gramáticas Tipo 3',
          'LIC: APD / Gramáticas Tipo 2',
          'Decidibles: MT que siempre para / Tipo 1 expandido',
          'T-Reconocibles: MT / Tipo 0',
          'Más allá: lenguajes que ninguna MT puede reconocer',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Lenguajes No Computables',
    blocks: [
      const TextBlock(
        'Existen lenguajes que ninguna MT puede reconocer. Esto se demuestra por '
        'un argumento de cardinalidad: hay más lenguajes (incontablemente infinitos) '
        'que MTs (contablemente infinitas).',
      ),
      const FormulaBlock(
        label: 'Argumento de cardinalidad:',
        formula: '|{MTs}| = ℵ₀  (contable)\n|{Lenguajes sobre Σ}| = 2^{ℵ₀}  (incontable)\n→ La mayoría de lenguajes son no computables',
      ),
      const TextBlock('La existencia de lenguajes no reconocibles no es una debilidad del modelo de Turing — es un límite fundamental de la computación en general.'),
    ],
  ),
];

final _u8Topic1 = <TheoryCard>[
  TheoryCard(
    title: 'El Problema de la Parada (Halting Problem)',
    blocks: [
      const TextBlock(
        'El problema de la parada (HP) pregunta: dado una MT M y una entrada w, '
        '¿se detiene M al procesar w? Turing demostró en 1936 que este problema '
        'es indecidible: ninguna MT puede responderlo para todos los casos.',
      ),
      const DefinitionBlock(
        'A_TM = {⟨M,w⟩ | M es una MT y M acepta w}\n'
        'HALT_TM = {⟨M,w⟩ | M es una MT y M para con entrada w}\n\n'
        'Teorema: A_TM y HALT_TM son indecidibles.',
      ),
    ],
  ),
  TheoryCard(
    title: 'Demostración: A_TM es Indecidible',
    blocks: [
      const TextBlock('La demostración usa un argumento de diagonalización similar al de Cantor. Suponer que A_TM es decidible lleva a una contradicción.'),
      const BulletBlock(
        title: 'Prueba por contradicción:',
        items: [
          '1. Suponer H decide A_TM: H(⟨M,w⟩) acepta ssi M acepta w',
          '2. Construir D(⟨M⟩): si H(⟨M,⟨M⟩⟩) acepta → rechazar, si rechaza → aceptar',
          '3. ¿Qué hace D con entrada ⟨D⟩?',
          '4. Si D acepta ⟨D⟩ → D rechaza ⟨D⟩ (contradicción)',
          '5. Si D rechaza ⟨D⟩ → D acepta ⟨D⟩ (contradicción)',
          '6. Conclusión: H no puede existir → A_TM indecidible ✓',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Diagonalización de Cantor',
    blocks: [
      const TextBlock(
        'La técnica de diagonalización, usada por Cantor para demostrar que los reales '
        'son incontables, es el motor de la demostración de Turing. La idea es '
        'construir un objeto que difiere de todos los objetos enumerados.',
      ),
      const ExampleBlock(
        title: 'Analogía con Cantor:',
        items: [
          ExItem('Cantor', 'construir real que difiere del i-ésimo en la posición i'),
          ExItem('Turing', 'construir MT que difiere de la i-ésima en la entrada i'),
          ExItem('Resultado', 'el objeto construido no puede estar en la lista'),
          ExItem('Conclusión', 'la lista no era completa → contradicción'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Consecuencias del Problema de la Parada',
    blocks: [
      const TextBlock('La indecidibilidad del problema de la parada tiene consecuencias profundas para la teoría y la práctica de la computación.'),
      const BulletBlock(
        title: 'Consecuencias inmediatas:',
        items: [
          'No existe verificador universal de programas',
          'No existe herramienta que detecte todos los bucles infinitos',
          'La verificación de software es fundamentalmente limitada',
          'El Teorema de Rice: todo problema no trivial sobre lenguajes de TMs es indecidible',
        ],
      ),
      const TextBlock('El Teorema de Rice es aún más fuerte: no existe ningún algoritmo para decidir ninguna propiedad no trivial del lenguaje de una MT (si es vacío, si es regular, si contiene cierta cadena, etc.).'),
    ],
  ),
];

final _u8Topic2 = <TheoryCard>[
  TheoryCard(
    title: 'Lenguajes co-Turing-Reconocibles',
    blocks: [
      const TextBlock(
        'Un lenguaje L es co-Turing-reconocible si su COMPLEMENTO L̄ es Turing-reconocible. '
        'Equivalentemente, existe una MT que rechaza toda cadena fuera de L '
        '(pero puede hacer bucle para cadenas en L).',
      ),
      const DefinitionBlock(
        'L es co-T-reconocible ↔ L̄ es T-reconocible\n\n'
        'co-T-reconocible ≠ T-reconocible en general:\n'
        'A_TM es T-reconocible pero NO co-T-reconocible',
      ),
    ],
  ),
  TheoryCard(
    title: 'Relación con la Decidibilidad',
    blocks: [
      const TextBlock('Existe una caracterización elegante de los lenguajes decidibles usando las clases T-reconocible y co-T-reconocible.'),
      const DefinitionBlock(
        'Teorema: L es decidible ↔ L es T-reconocible Y co-T-reconocible',
      ),
      const BulletBlock(
        title: 'Demostración (idea):',
        items: [
          '(→) Si L decide → L acepta todo L y rechaza todo L̄: ambos reconocibles',
          '(←) Sean M₁ reconocedor de L y M₂ reconocedor de L̄',
          '  Ejecutar M₁ y M₂ en paralelo en w',
          '  Alguno parará: si M₁ para primero → aceptar; si M₂ → rechazar',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Reducciones entre Problemas',
    blocks: [
      const TextBlock(
        'Una reducción mapea instancias de un problema A a instancias de un problema B '
        'de forma que: w ∈ A ↔ f(w) ∈ B. Si B es decidible y existe la reducción, '
        'entonces A también es decidible.',
      ),
      const FormulaBlock(
        label: 'Reducción (mapping reduction):',
        formula: 'A ≤_m B  (A se reduce a B)\nSi B decidible → A decidible\nSi A indecidible → B indecidible',
      ),
      const TextBlock('Las reducciones son la herramienta principal para demostrar indecidibilidad. Se reduce un problema conocido como indecidible (A_TM) al nuevo problema.'),
    ],
  ),
  TheoryCard(
    title: 'Ejemplos de Problemas Indecidibles',
    blocks: [
      const TextBlock('Muchos problemas naturales sobre MTs y programas son indecidibles. Se demuestran reduciendo desde A_TM o HALT_TM.'),
      const BulletBlock(
        title: 'Problemas indecidibles (via reducción):',
        items: [
          'VACÍO_TM = {⟨M⟩ | L(M) = ∅}  →  indecidible',
          'REGULAR_TM = {⟨M⟩ | L(M) es regular}  →  indecidible',
          'EQ_TM = {⟨M₁,M₂⟩ | L(M₁) = L(M₂)}  →  indecidible',
          '¿Termina este programa? → indecidible (HALT)',
          '¿Pasa este test? → indecidible en general',
        ],
      ),
    ],
  ),
];

final _u8Topic3 = <TheoryCard>[
  TheoryCard(
    title: 'Complejidad Computacional: Clase P',
    blocks: [
      const TextBlock(
        'La teoría de la complejidad estudia los RECURSOS necesarios para resolver '
        'problemas decidibles: tiempo y espacio. La clase P contiene los problemas '
        'que pueden resolverse eficientemente.',
      ),
      const DefinitionBlock(
        'P = clase de lenguajes decidibles en tiempo POLINOMIAL:\n'
        'L ∈ P ↔ ∃ MT M y polinomio p(n) tal que M decide L en tiempo p(n)',
      ),
      const BulletBlock(
        title: 'Ejemplos en P:',
        items: [
          'Ordenamiento (sort): O(n log n)',
          'Camino mínimo (Dijkstra): O(n²)',
          'Primalidad (AKS, 2002): O(n⁶) — polinomial en dígitos',
          'Todo lenguaje regular: O(n)',
          'Todo LIC (CYK): O(n³)',
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'Clase NP y Verificación',
    blocks: [
      const TextBlock(
        'La clase NP contiene los problemas que pueden VERIFICARSE eficientemente: '
        'dada una solución candidata, se puede verificar en tiempo polinomial si '
        'es correcta. No es lo mismo que encontrar la solución.',
      ),
      const DefinitionBlock(
        'L ∈ NP ↔ existe un verificador V tal que:\n'
        '  • w ∈ L ↔ ∃ certificado c: V(w, c) acepta en tiempo p(|w|)\n'
        'Equivalentemente: existe una MTND que decide L en tiempo polinomial',
      ),
      const ExampleBlock(
        title: 'Ejemplo: Satisfacibilidad (SAT)',
        items: [
          ExItem('Problema', '¿Existe asignación que satisface φ?'),
          ExItem('Verificar', 'Dada asignación, evaluar φ: O(n)'),
          ExItem('Encontrar', '¿Cómo?  →  sin algoritmo polinomial conocido'),
          ExItem('SAT ∈ NP', 'verificación eficiente ✓'),
        ],
      ),
    ],
  ),
  TheoryCard(
    title: 'El Problema P vs NP',
    blocks: [
      const TextBlock(
        '¿P = NP? Es la pregunta más importante de las ciencias de la computación. '
        'Si P = NP, entonces todo problema verificable eficientemente sería también '
        'resoluble eficientemente. Casi todos los expertos creen que P ≠ NP.',
      ),
      const BulletBlock(
        title: 'Implicaciones de P = NP:',
        items: [
          'Criptografía moderna dejaría de ser segura',
          'Inteligencia artificial avanzaría radicalmente',
          'Muchos problemas de optimización serían fáciles',
          'Diseño de fármacos, logística → resolubles en segundos',
        ],
      ),
      const TextBlock('El problema P vs NP es uno de los 7 "Problemas del Milenio" del Clay Mathematics Institute, con un premio de 1 millón de dólares por su solución.'),
    ],
  ),
  TheoryCard(
    title: 'NP-Completitud y Reducciones',
    blocks: [
      const TextBlock(
        'Un problema es NP-completo si está en NP Y es NP-difícil (todo problema en NP '
        'se reduce a él en tiempo polinomial). Los problemas NP-completos son los "más '
        'difíciles" de NP.',
      ),
      const BulletBlock(
        title: 'Problemas NP-completos clásicos:',
        items: [
          'SAT (Satisfacibilidad Booleana) — primero en demostrarse: Teorema de Cook',
          '3-SAT, CLIQUE, Coloreado de grafos',
          'Problema del viajante (TSP)',
          'Mochila (Knapsack)',
          'Suma de subconjuntos',
        ],
      ),
      const TextBlock('Si se encuentra un algoritmo polinomial para UN SOLO problema NP-completo, entonces P = NP y todos los demás también serían resolubles en tiempo polinomial.'),
    ],
  ),
];

// ═════════════════════════════════════════════════════════════════════════════
// DEFINICIONES DE TEMAS POR UNIDAD (kUnitTopics)
// ═════════════════════════════════════════════════════════════════════════════

class UnitTopicDef {
  final String name;
  final String subtitle;
  final List<String> theoreticalTopics;
  final List<String> practicalTopics;

  const UnitTopicDef({
    required this.name,
    required this.subtitle,
    required this.theoreticalTopics,
    required this.practicalTopics,
  });
}

const Map<int, List<UnitTopicDef>> kUnitTopics = {
  // ── Unidad 0: Introducción (prueba de sonidos y medalla) ─────────────────
  -1: [
    UnitTopicDef(
      name: 'Fundamentos de Autómatas',
      subtitle: '10 preguntas básicas',
      theoreticalTopics: ['autómatas', 'lenguajes', 'expresiones regulares'],
      practicalTopics:   ['autómatas', 'lenguajes'],
    ),
  ],
  // ── Unidad 1: Cadenas y Lenguajes ──────────────────────────────────────────
  0: [
    UnitTopicDef(
      name: 'Alfabetos y Longitudes',
      subtitle: 'Símbolos, cadenas y |w|',
      theoreticalTopics: ['Definiciones básicas', 'Longitud de cadenas', 'Propiedades de longitud', 'Cardinalidad', 'Cardinalidad de Σⁿ', 'Pertenencia a Σⁿ'],
      practicalTopics: ['Cardinalidad de Σⁿ', 'Demostración: |uv| = |u| + |v|', 'Principio de Inducción Matemática'],
    ),
    UnitTopicDef(
      name: 'Concatenación',
      subtitle: 'Cadenas, lenguajes y potencias',
      theoreticalTopics: ['Concatenación', 'Concatenación de lenguajes', 'Potencias de cadenas', 'Potencias de lenguajes'],
      practicalTopics: ['Operaciones sobre lenguajes', 'Pertenencia a lenguajes'],
    ),
    UnitTopicDef(
      name: 'Clausura de Kleene',
      subtitle: 'Σ*, Σ+ y propiedades',
      theoreticalTopics: ['Clausura de Kleene', 'Clausura de Kleene — propiedades', 'Clausura positiva', 'Propiedades de Kleene'],
      practicalTopics: ['Pertenencia a lenguajes', 'Cálculo de ĝδ — repaso'],
    ),
    UnitTopicDef(
      name: 'Lenguajes y Operaciones',
      subtitle: 'Finitos, infinitos y operaciones',
      theoreticalTopics: ['Lenguaje universal', 'Lenguaje vacío', 'Operaciones sobre lenguajes', 'Reflexión de lenguajes'],
      practicalTopics: ['Complemento de lenguajes', 'Reflexión de lenguajes', 'Reflexión de (A·B)R = BR·AR'],
    ),
  ],

  // ── Unidad 2: Autómatas Finitos Deterministas ──────────────────────────────
  1: [
    UnitTopicDef(
      name: 'Definición Formal del AFD',
      subtitle: 'La 5-tupla (Q, Σ, δ, q₀, F)',
      theoreticalTopics: ['Definición formal de AFD', 'Propiedades del AFD', 'Estados accesibles'],
      practicalTopics: ['Diseño de AFD paso a paso', 'Palabras aceptadas'],
    ),
    UnitTopicDef(
      name: 'Función de Transición y Tablas',
      subtitle: 'δ, δ̂ y tablas de transición',
      theoreticalTopics: ['Función de transición extendida', 'Lenguaje aceptado', 'Diseño de AFD'],
      practicalTopics: ['Traza de AFD', 'Función de transición extendida'],
    ),
    UnitTopicDef(
      name: 'Procesamiento de Cadenas',
      subtitle: 'Aceptación, rechazo y trazas',
      theoreticalTopics: ['Múltiplos en binario', 'Lenguaje aceptado', 'AFD para múltiplos de 6 en binario'],
      practicalTopics: ['Palabras aceptadas', 'Traza de AFD', 'AFD para cadenas con par número de ceros'],
    ),
    UnitTopicDef(
      name: 'Propiedades de Cerradura',
      subtitle: 'Unión, complemento e intersección',
      theoreticalTopics: ['Lenguajes regulares', 'Complemento de lenguaje', 'Lenguaje del autómata complemento'],
      practicalTopics: ['Lenguajes regulares vs no regulares', 'Diseño de AFD paso a paso'],
    ),
  ],

  // ── Unidad 3: AFN ──────────────────────────────────────────────────────────
  2: [
    UnitTopicDef(
      name: 'Diferencias entre AFN y AFD',
      subtitle: 'No-determinismo y 𝒫(Q)',
      theoreticalTopics: ['Definición formal de AFD', 'Propiedades del AFD', 'Propiedades de AFN', 'Lenguaje aceptado'],
      practicalTopics: ['Diseño de AFN', 'Palabras aceptadas', 'Traza de AFN'],
    ),
    UnitTopicDef(
      name: 'Transiciones Vacías (λ)',
      subtitle: 'AFN-λ y λ-clausura',
      theoreticalTopics: ['Transiciones vacías', 'λ-clausura', 'Propiedades de AFN-λ'],
      practicalTopics: ['Cálculo de λ-clausura', 'Eliminación de λ-transiciones'],
    ),
    UnitTopicDef(
      name: 'Construcción de Subconjuntos',
      subtitle: 'Conversión AFN → AFD',
      theoreticalTopics: ['Construcción de subconjuntos', 'Equivalencia AFN-AFD', 'AFN a AFD'],
      practicalTopics: ['AFN a AFD conversión', 'Tabla de subconjuntos'],
    ),
    UnitTopicDef(
      name: 'Minimización de Estados',
      subtitle: 'Estados equivalentes y AFD mínimo',
      theoreticalTopics: ['Equivalencia de estados', 'Minimización de AFD', 'Estados distinguibles'],
      practicalTopics: ['Tabla de distinguibilidad', 'Minimización paso a paso'],
    ),
  ],

  // ── Unidad 4: Expresiones Regulares ───────────────────────────────────────
  3: [
    UnitTopicDef(
      name: 'Operadores Básicos de ER',
      subtitle: 'Unión, concatenación y estrella',
      theoreticalTopics: ['Expresiones regulares', 'Unión de lenguajes', 'Operadores básicos'],
      practicalTopics: ['Identificación en ER', 'ER a lenguaje'],
    ),
    UnitTopicDef(
      name: 'Identificación de Cadenas en ER',
      subtitle: 'Membresía y matching',
      theoreticalTopics: ['Expresiones regulares', 'Lenguaje de una ER', 'Identidades algebraicas'],
      practicalTopics: ['Membership testing', 'ER a AFN', 'Diseño de ER'],
    ),
    UnitTopicDef(
      name: 'Gramáticas Regulares',
      subtitle: 'Lineales por derecha e izquierda',
      theoreticalTopics: ['Gramáticas regulares', 'Jerarquía de Chomsky', 'Gramática lineal por derecha'],
      practicalTopics: ['Gramática a AFD', 'Diseño de gramáticas regulares'],
    ),
    UnitTopicDef(
      name: 'Lema de Bombeo',
      subtitle: 'Demostrar no-regularidad',
      theoreticalTopics: ['Lema de Bombeo', 'No-regularidad', 'Lenguajes no regulares'],
      practicalTopics: ['Aplicación del Lema de Bombeo', 'Demostración de no-regularidad'],
    ),
  ],

  // ── Unidad 5: GIC ─────────────────────────────────────────────────────────
  4: [
    UnitTopicDef(
      name: 'GIC y Derivaciones',
      subtitle: 'Definición, producciones y ⇒',
      theoreticalTopics: ['Gramáticas IC', 'Definición de GIC', 'Derivaciones', 'Lenguaje de GIC'],
      practicalTopics: ['Derivaciones leftmost', 'Derivaciones rightmost', 'Construcción de GIC'],
    ),
    UnitTopicDef(
      name: 'Árboles de Derivación y Ambigüedad',
      subtitle: 'Parse trees y gramáticas ambiguas',
      theoreticalTopics: ['Árboles de derivación', 'Ambigüedad en GIC', 'Gramáticas ambiguas'],
      practicalTopics: ['Construcción de árboles', 'Eliminación de ambigüedad'],
    ),
    UnitTopicDef(
      name: 'Formas Normales',
      subtitle: 'FNC, FNG y BNF',
      theoreticalTopics: ['Forma Normal de Chomsky', 'Forma Normal de Greibach', 'BNF'],
      practicalTopics: ['Conversión a FNC', 'Conversión a FNG', 'Eliminación de λ-producciones'],
    ),
    UnitTopicDef(
      name: 'Construcción de Gramáticas',
      subtitle: 'Palíndromos, balanceados y más',
      theoreticalTopics: ['Construcción de GIC', 'Propiedades de LIC', 'Lenguajes IC'],
      practicalTopics: ['GIC para palíndromos', 'GIC para paréntesis balanceados', 'Diseño de GIC'],
    ),
  ],

  // ── Unidad 6: APD ─────────────────────────────────────────────────────────
  5: [
    UnitTopicDef(
      name: 'Componentes del APD',
      subtitle: 'Pila, Γ y símbolo inicial Z₀',
      theoreticalTopics: ['Definición formal de APD', 'Alfabeto de pila', 'Configuraciones de APD'],
      practicalTopics: ['Diseño de APD', 'Traza de APD'],
    ),
    UnitTopicDef(
      name: 'Modos de Aceptación',
      subtitle: 'Estado final vs pila vacía',
      theoreticalTopics: ['Aceptación por estado final', 'Aceptación por pila vacía', 'Equivalencia entre modos'],
      practicalTopics: ['APD con pila vacía', 'APD con estado final', 'Conversión entre modos'],
    ),
    UnitTopicDef(
      name: 'Diseño de APDs',
      subtitle: '{0ⁿ1ⁿ}, palíndromos y más',
      theoreticalTopics: ['Diseño de APD', 'APD determinista', 'APD no determinista'],
      practicalTopics: ['APD para 0n1n', 'APD para palíndromos', 'APD para paréntesis'],
    ),
    UnitTopicDef(
      name: 'Equivalencia APD ↔ GIC',
      subtitle: 'Teorema de equivalencia y cerradura',
      theoreticalTopics: ['Equivalencia APD-GIC', 'GIC a APD', 'Propiedades de LIC'],
      practicalTopics: ['Conversión GIC a APD', 'Cerradura de LIC'],
    ),
  ],

  // ── Unidad 7: Máquinas de Turing ──────────────────────────────────────────
  6: [
    UnitTopicDef(
      name: 'Modelo de la MT',
      subtitle: 'Cinta, cabeza y definición formal',
      theoreticalTopics: ['Máquina de Turing', 'Modelo de cinta infinita', 'Definición formal de MT'],
      practicalTopics: ['Traza de MT', 'Diseño básico de MT'],
    ),
    UnitTopicDef(
      name: 'Función de Transición Parcial',
      subtitle: 'Configuraciones y cómputo',
      theoreticalTopics: ['Función de transición parcial', 'Configuraciones de MT', 'Cómputo de MT'],
      practicalTopics: ['Traza de MT', 'Diseño de MT paso a paso'],
    ),
    UnitTopicDef(
      name: 'Diseño de MTs',
      subtitle: 'Funciones y reconocimiento',
      theoreticalTopics: ['Diseño de MT', 'MT para funciones aritméticas', 'Tesis de Church-Turing'],
      practicalTopics: ['MT para sumar', 'MT para reconocer lenguajes', 'Técnicas de diseño'],
    ),
    UnitTopicDef(
      name: 'Variantes de MT',
      subtitle: 'Multicinta, no-determinista y MTU',
      theoreticalTopics: ['MT multicinta', 'MT no determinista', 'Máquina de Turing Universal'],
      practicalTopics: ['Equivalencia de variantes', 'Simulación de multicinta'],
    ),
  ],

  // ── Unidad 8: Decidibilidad y Computabilidad ──────────────────────────────
  7: [
    UnitTopicDef(
      name: 'Decidibles vs Turing-Reconocibles',
      subtitle: 'Clases de lenguajes y jerarquía',
      theoreticalTopics: ['Lenguajes decidibles', 'Turing-reconocibles', 'Jerarquía de lenguajes', 'Lenguajes no computables'],
      practicalTopics: ['Clasificación de lenguajes', 'Decidibilidad'],
    ),
    UnitTopicDef(
      name: 'El Problema de la Parada',
      subtitle: 'Halting Problem e indecidibilidad',
      theoreticalTopics: ['Problema de la parada', 'Indecidibilidad', 'Diagonalización'],
      practicalTopics: ['Demostración de indecidibilidad', 'Reducción desde A_TM'],
    ),
    UnitTopicDef(
      name: 'Lenguajes co-Turing-Reconocibles',
      subtitle: 'Complemento y reducciones',
      theoreticalTopics: ['co-Turing-reconocible', 'Reducciones computacionales', 'Problemas indecidibles'],
      practicalTopics: ['Reducción mapping', 'Clasificación de problemas'],
    ),
    UnitTopicDef(
      name: 'Complejidad P y NP',
      subtitle: 'Clases P, NP y NP-completitud',
      theoreticalTopics: ['Clase P', 'Clase NP', 'NP-completitud', 'Problema P vs NP'],
      practicalTopics: ['Verificación en NP', 'Reducción polinomial', 'NP-completo'],
    ),
  ],
};