/*
 * Copyright (c) 2010-2026 OTClient <https://github.com/edubart/otclient>
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in
 * all copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
 * THE SOFTWARE.
 */

#include "paperdoll.h"
#include "animator.h"
#include "thingtype.h"
#include "thingtypemanager.h"

#include <framework/graphics/paintershaderprogram.h>
#include <framework/graphics/shadermanager.h>
#include <framework/core/clock.h>
#include <framework/graphics/drawpoolmanager.h>

PaperdollPtr Paperdoll::clone()
{
    auto obj = std::make_shared<Paperdoll>();
    *(obj.get()) = *this;

    return obj;
}

void Paperdoll::draw(const Point& dest, uint16_t animationPhase, bool mount, bool isOnTop, bool drawThings, const Color& color, LightView* lightView) {
    auto* const thingType = getThingType();
    if (!thingType)
        return;

    if (mount && !m_showOnMount)
        return;

    const auto& dirControl = m_offsetDirections[mount][m_direction];
    if (dirControl.onTop != isOnTop)
        return;

    if (!m_useMountPattern)
        mount = false;

    if (!m_canDrawOnUI && g_drawPool.getCurrentType() == DrawPoolType::FOREGROUND)
        return;

    if (m_shader) g_drawPool.setShaderProgram(m_shader, true);
    if (m_opacity < 100) g_drawPool.setOpacity(getOpacity(), true);

    const auto& point = dest - (dirControl.offset * g_drawPool.getScaleFactor());
    const int animation = animationPhase == 0 ? getCurrentAnimationPhase() : animationPhase;

    const auto oldScaleFactor = g_drawPool.getScaleFactor();

    g_drawPool.setScaleFactor(m_sizeFactor);

    if (!drawThings) {
        thingType->draw(point, 0, m_direction, 0, 0, animation, color, false, lightView);
    } else {
        // mmo-jjk: o corpo da camada saia aqui com o z 0 (em pe) e de novo no laco abaixo com o z da montaria: montado, a
        // camada com pose montada (useMountPattern) aparecia duas vezes, em pe e sentada. Agora este desenho usa o mesmo z.
        if (!m_onlyAddon)
            thingType->draw(point, 0, m_direction, 0, static_cast<uint8_t>(mount), animation, color, drawThings, lightView);

        for (int yPattern = 0; yPattern < thingType->getNumPatternY(); ++yPattern) {
            if (yPattern == 0 && m_onlyAddon)
                continue;

            // continue if we dont have this addon
            if (yPattern > 0 && !(m_addons & (1 << (yPattern - 1))))
                continue;

            if (m_shader)
                g_drawPool.setShaderProgram(m_shader, true);

            thingType->draw(point, 0, m_direction, yPattern, static_cast<uint8_t>(mount), animation, color);

            if (thingType->getLayers() > 1) {
                g_drawPool.setCompositionMode(CompositionMode::MULTIPLY);
                thingType->draw(dest, SpriteMaskYellow, m_direction, yPattern, static_cast<uint8_t>(mount), animationPhase, getHeadColor());
                thingType->draw(dest, SpriteMaskRed, m_direction, yPattern, static_cast<uint8_t>(mount), animationPhase, getBodyColor());
                thingType->draw(dest, SpriteMaskGreen, m_direction, yPattern, static_cast<uint8_t>(mount), animationPhase, getLegsColor());
                thingType->draw(dest, SpriteMaskBlue, m_direction, yPattern, static_cast<uint8_t>(mount), animationPhase, getFeetColor());
                g_drawPool.resetCompositionMode();
            }
        }
    }

    g_drawPool.setScaleFactor(oldScaleFactor);
}

void Paperdoll::drawLight(const Point& dest, bool mount, LightView* lightView) {
    if (!lightView) return;

    const auto& dirControl = m_offsetDirections[mount][m_direction];
    draw(dest, 0, mount, dirControl.onTop, false, Color::white, lightView);
}

// mmo-jjk: busca pelo id a cada uso. Guardar o ponteiro derrubava o cliente: ao recarregar os graficos (saida do jogo depois de uma
// atualizacao), os ThingType antigos sao apagados e a camada continuava desenhando um deles.
ThingType* Paperdoll::getThingType() const
{
    return m_thingId > 0 && g_things.isValidDatId(m_thingId, ThingCategoryCreature) ? g_things.getRawThingType(m_thingId, ThingCategoryCreature) : nullptr;
}

int Paperdoll::getCurrentAnimationPhase()
{
    auto* const thingType = getThingType();
    if (!thingType)
        return 0;

    const auto* animator = thingType->getIdleAnimator();
    if (!animator && thingType->isAnimateAlways())
        animator = thingType->getAnimator();

    if (animator)
        return animator->getPhaseAt(m_animationTimer, getSpeed());

    if (thingType->isCreature() && thingType->isAnimateAlways()) {
        const int animationPhases = thingType->getAnimationPhases();
        const float speed = getSpeed();
        if (animationPhases <= 0 || speed <= 0.f) return 0;

        const int ticksPerFrame = std::max<int>(1, static_cast<int>(std::round((1000.0 / animationPhases) / speed)));
        const long long animationPeriod = static_cast<long long>(ticksPerFrame) * animationPhases;
        if (animationPeriod <= 0) return 0;

        return static_cast<int>((g_clock.millis() % animationPeriod) / ticksPerFrame);
    }

    return 0;
}

void Paperdoll::setShader(const std::string_view name) { m_shader = g_shaders.getShader(name); }

void Paperdoll::reset() {
    m_onlyAddon = false;
    m_canDrawOnUI = true;

    m_addons = 0;
    m_sizeFactor = 1.f;
    for (auto& pattern : m_offsetDirections)
        pattern.fill(DirControl());
}

void Paperdoll::setOnTop(bool onTop) {
    for (auto& pattern : m_offsetDirections)
        for (auto& control : pattern)
            control.onTop = onTop;
}

void Paperdoll::setOffset(int16_t x, int16_t y) {
    for (auto& control : m_offsetDirections[0])
        control.offset = { x, y };
}

void Paperdoll::setOnTopByDir(Otc::Direction direction, bool onTop) {
    m_offsetDirections[0][direction].onTop = onTop;
}

void Paperdoll::setMountOffset(int16_t x, int16_t y) {
    for (auto& control : m_offsetDirections[1])
        control.offset = { x, y };
}

void Paperdoll::setMountOnTopByDir(Otc::Direction direction, bool onTop) {
    m_offsetDirections[1][direction].onTop = onTop;
}
