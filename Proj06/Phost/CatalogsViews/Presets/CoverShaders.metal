//
//  CoverShaders.metal
//  Phost
//
//  Shaders 2D das capas prontas. Todos são `colorEffect` do SwiftUI:
//  recebem a posição do pixel e devolvem a cor dele.
//  Ideia geral: gerar um "campo" animado barato (só senos, sem texturas de ruído)
//  e pintar esse campo em 3 faixas de cor sólidas, para o visual ficar flat.
//

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Pinta `v` em três faixas de cor sólidas (c1 | c2 | c3), cortando em `a` e `b`.
/// `e` é a largura da borda suavizada, para os cortes não ficarem serrilhados.
static half4 bands(float v, half4 c1, half4 c2, half4 c3, float a, float b, float e) {
    half4 col = mix(c1, c2, half(smoothstep(a - e, a + e, v)));
    return mix(col, c3, half(smoothstep(b - e, b + e, v)));
}

/// Onda triangular de 0 a 1 com período 2π. Parecida com seno, mas com inclinação
/// constante: todas as bordas entre faixas ficam com a mesma nitidez.
static float tri(float x) {
    return abs(fract(x / 6.2831853) * 2.0 - 1.0);
}

/// Coordenadas com origem no centro; o eixo y vai de -0.5 a 0.5.
static float2 centered(float2 position, float2 size) {
    return (position - 0.5 * size) / max(size.y, 1.0);
}

/// Warp de domínio feito só com senos: cada passo empurra o ponto
/// pela onda do passo anterior, o que dá o efeito de tinta se espalhando.
/// A amplitude cai com 1/i²: a onda grande é forte o bastante para enrolar
/// (os redemoinhos) e as pequenas quase não mexem, então não aparecem tremidos nem pontas.
static float2 swirl(float2 p, float t) {
    for (int i = 1; i < 5; i++) {
        float fi = float(i);
        float amp = 1.4 / (fi * fi);
        p.x += amp * sin(fi * 1.0 * p.y + t * 0.30 + fi * 1.3);
        p.y += amp * cos(fi * 0.9 * p.x - t * 0.25 + fi * 2.1);
    }
    return p;
}

/// Quanto o campo muda de um pixel para o vizinho. Usado como largura da borda
/// suavizada: assim ela tem ~1 pixel em qualquer lugar, mesmo onde o warp estica o desenho.
static float pixelStep(float v, float vRight, float vDown) {
    // O teto evita bordas enormes onde o campo explode (centro das bolhas da lava).
    return clamp(length(float2(vRight - v, vDown - v)), 1e-4, 0.2);
}

/// Campo do fluido, de 0 a 1.
static float liquidField(float2 position, float2 size, float time) {
    float2 p = swirl(centered(position, size) * 3.0, time);
    return tri(1.3 * p.x + 0.9 * p.y);
}

/// Fluido em manchas largas (parecido com tinta na água).
[[ stitchable ]] half4 liquid(float2 position, half4 color, float2 size, float time,
                              half4 c1, half4 c2, half4 c3) {
    float v = liquidField(position, size, time);
    float e = pixelStep(v, liquidField(position + float2(1, 0), size, time),
                           liquidField(position + float2(0, 1), size, time));
    return bands(v, c1, c2, c3, 0.45, 0.78, e);
}

/// Mesmo fluido, mas só as cristas aparecem: listras claras finas sobre fundo escuro.
[[ stitchable ]] half4 ink(float2 position, half4 color, float2 size, float time,
                           half4 c1, half4 c2, half4 c3) {
    float v = liquidField(position, size, time);
    float e = pixelStep(v, liquidField(position + float2(1, 0), size, time),
                           liquidField(position + float2(0, 1), size, time));
    return bands(v, c1, c2, c3, 0.72, 0.88, e);
}

static float marbleField(float2 position, float2 size, float time) {
    float2 p = swirl(centered(position, size) * 2.0, time * 0.7);
    return tri(p.x * 3.0 + p.y * 1.5);
}

/// Fluido em listras que se retorcem (mármore).
[[ stitchable ]] half4 marble(float2 position, half4 color, float2 size, float time,
                              half4 c1, half4 c2, half4 c3) {
    float v = marbleField(position, size, time);
    float e = pixelStep(v, marbleField(position + float2(1, 0), size, time),
                           marbleField(position + float2(0, 1), size, time));
    return bands(v, c1, c2, c3, 0.45, 0.80, e);
}

/// Topo (curvas de nível): o fluido vira um "terreno" suave e cada altura
/// inteira de `levels` vira uma linha fina. Uma linha a cada três é mais grossa e usa c3.
/// c1 = fundo, c2 = linhas finas, c3 = linhas grossas.
static float topoField(float2 position, float2 size, float time) {
    float2 p = swirl(centered(position, size) * 1.6, time * 0.45);
    return 0.5 + 0.25 * (sin(p.x * 1.1) + cos(p.y * 1.3));
}

[[ stitchable ]] half4 topo(float2 position, half4 color, float2 size, float time,
                            half4 c1, half4 c2, half4 c3) {
    const float levels = 9.0;
    float v = topoField(position, size, time);
    // Quanto o "andar" muda por pixel: dá a espessura da linha em pixels, em qualquer inclinação.
    float perPixel = levels * pixelStep(v, topoField(position + float2(1, 0), size, time),
                                       topoField(position + float2(0, 1), size, time));
    float f = v * levels;
    float dist = abs(fract(f + 0.5) - 0.5);           // distância até a linha mais próxima
    bool major = fmod(floor(f + 0.5), 3.0) < 0.5;
    float width = major ? 1.4 : 0.7;                  // em pixels
    float line = 1.0 - smoothstep(width * perPixel, (width + 1.0) * perPixel, dist);
    return mix(c1, major ? c3 : c2, half(line));
}

/// Seda: o mesmo warp, mas com o eixo y achatado, então as listras viram dobras
/// longas na horizontal, como cetim.
static float silkField(float2 position, float2 size, float time) {
    float2 c = centered(position, size);
    float2 p = swirl(float2(c.x * 0.8, c.y * 0.35) * 2.4, time * 0.5);
    return tri(p.x * 2.2 + p.y);
}

[[ stitchable ]] half4 silk(float2 position, half4 color, float2 size, float time,
                            half4 c1, half4 c2, half4 c3) {
    float v = silkField(position, size, time);
    float e = pixelStep(v, silkField(position + float2(1, 0), size, time),
                           silkField(position + float2(0, 1), size, time));
    return bands(v, c1, c2, c3, 0.40, 0.76, e);
}

/// Revelação (vazamento de luz de filme): uma rampa diagonal que clareia para o
/// canto de cima à direita, com a borda ondulando pelo warp. c1 = escuro, c2 = luz, c3 = centro da luz.
static float lightLeakField(float2 position, float2 size, float time) {
    float2 c = centered(position, size);
    float2 p = swirl(c * 1.2, time * 0.6);
    // y do SwiftUI cresce para baixo, por isso o "- c.y".
    return 0.45 + 0.5 * (c.x * 0.9 - c.y * 0.7) + 0.16 * sin(p.x * 1.3 + p.y);
}

[[ stitchable ]] half4 lightLeak(float2 position, half4 color, float2 size, float time,
                                 half4 c1, half4 c2, half4 c3) {
    float v = lightLeakField(position, size, time);
    float e = pixelStep(v, lightLeakField(position + float2(1, 0), size, time),
                           lightLeakField(position + float2(0, 1), size, time));
    return bands(v, c1, c2, c3, 0.55, 0.80, e);
}
