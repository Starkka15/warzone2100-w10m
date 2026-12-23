/*
	This file is part of Warzone 2100.
	Copyright (C) 2026  Warzone 2100 Project

	Warzone 2100 is free software; you can redistribute it and/or modify
	it under the terms of the GNU General Public License as published by
	the Free Software Foundation; either version 2 of the License, or
	(at your option) any later version.

	Warzone 2100 is distributed in the hope that it will be useful,
	but WITHOUT ANY WARRANTY; without even the implied warranty of
	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
	GNU General Public License for more details.

	You should have received a copy of the GNU General Public License
	along with Warzone 2100; if not, write to the Free Software
	Foundation, Inc., 51 Franklin St, Fifth Floor, Boston, MA 02110-1301 USA
*/
/** @file
 *  On-screen controls for playing with a touchscreen alone. See touchcontrols.h.
 */

#include "touchcontrols.h"

#if defined(WZ_TOUCH_CONTROLS)

#include "lib/framework/frame.h"
#include "lib/ivis_opengl/pieblitfunc.h"
#include "lib/ivis_opengl/piepalette.h"
#include "lib/ivis_opengl/textdraw.h"
#include "lib/widget/widget.h"
#include "lib/widget/button.h"
#include "lib/widget/form.h"

#include "display.h"
#include "hci.h"
#include "keybind.h"

#include <algorithm>
#include <array>
#include <memory>

namespace
{

// The arrows scroll the map, or turn and tilt the camera. (Kept while the controls are
// taken away and put back; which click a tap is, is the game's "RightClickOrders" setting.)
bool rotateMode = false;

class TouchButton : public W_BUTTON
{
public:
	TouchButton()
	{
		FontID = font_regular_bold;
	}

	void display(int xOffset, int yOffset) override
	{
		const int x0 = x() + xOffset;
		const int y0 = y() + yOffset;
		const int x1 = x0 + width();
		const int y1 = y0 + height();
		const bool isDown = (getState() & (WBUT_DOWN | WBUT_LOCK | WBUT_CLICKLOCK)) != 0;

		// see-through, so that the map under the controls is not lost
		pie_UniTransBoxFill(static_cast<float>(x0), static_cast<float>(y0), static_cast<float>(x1), static_cast<float>(y1), pal_RGBA(0, 0, 0, isDown ? 200 : 128));
		iV_Box(x0, y0, x1, y1, isDown ? pal_RGBA(255, 200, 0, 255) : pal_RGBA(100, 100, 100, 200));

		if (!pText.isEmpty())
		{
			const int textWidth = iV_GetTextWidth(pText, FontID);
			const int textX = x0 + (width() - textWidth) / 2;
			const int textY = y0 + (height() - iV_GetTextLineSize(FontID)) / 2 - iV_GetTextAboveBase(FontID);
			iV_SetTextColour(WZCOL_TEXT_BRIGHT);
			iV_DrawText(pText.toUtf8().c_str(), textX, textY, FontID);
		}
	}
};

// Holds the buttons; draws nothing itself, and is only as big as the cluster, so that
// taps beside it reach the map.
class TouchControlsOverlay : public WIDGET
{
public:
	void display(int, int) override { }

	std::shared_ptr<TouchButton> click, mode, left, up, right, down, zoomIn, zoomOut;
};

std::weak_ptr<TouchControlsOverlay> currentOverlay;

const char* clickModeText()
{
	return getRightClickOrders() ? "RIGHT CLICK" : "LEFT CLICK";
}

const char* arrowModeText()
{
	return rotateMode ? "ROTATE" : "SCROLL";
}

struct ClusterMetrics
{
	int key;    ///< side of an arrow / zoom button
	int toggle; ///< height of the two mode buttons
	int gap;
	int margin;
	int width() const { return 3 * key + 2 * gap; }
	int height() const { return 2 * key + 2 * toggle + 3 * gap; }
};

// Sized for fingers: an eighth of the screen's height a key (the TouchPad's were 80 of 768 rows)
ClusterMetrics clusterMetrics()
{
	ClusterMetrics m;
	m.key = std::max(64, std::min(110, static_cast<int>(screenHeight) / 8));
	m.toggle = (m.key * 5) / 8;
	m.gap = 5;
	m.margin = 10;
	return m;
}

bool isHeld(const std::shared_ptr<TouchButton>& button)
{
	return button && (button->getState() & WBUT_DOWN) != 0;
}

} // anonymous namespace

void touchControlsAdd()
{
	if (currentOverlay.lock() || psWScreen == nullptr)
	{
		return;
	}

	auto overlay = std::make_shared<TouchControlsOverlay>();
	psWScreen->psForm->attach(overlay);

	auto addButton = [&overlay](const char* text, const char* tip) {
		auto button = std::make_shared<TouchButton>();
		overlay->attach(button);
		button->setString(WzString::fromUtf8(text));
		button->setTip(tip);
		return button;
	};
	overlay->click   = addButton(clickModeText(), _("Taps on the map left or right click"));
	overlay->mode    = addButton(arrowModeText(), _("Arrows scroll or rotate the camera"));
	overlay->left    = addButton("<", _("Scroll Left"));
	overlay->up      = addButton("^", _("Scroll Up"));
	overlay->right   = addButton(">", _("Scroll Right"));
	overlay->zoomIn  = addButton("+", _("Zoom In"));
	overlay->down    = addButton("v", _("Scroll Down"));
	overlay->zoomOut = addButton("-", _("Zoom Out"));

	overlay->click->addOnClickHandler([](W_BUTTON& button) {
		setRightClickOrders(!getRightClickOrders());
		button.setString(WzString::fromUtf8(clickModeText()));
	});
	overlay->mode->addOnClickHandler([](W_BUTTON& button) {
		rotateMode = !rotateMode;
		button.setString(WzString::fromUtf8(arrowModeText()));
	});
	overlay->zoomIn->addOnClickHandler([](W_BUTTON&) {
		kf_Zoom(-1)();
	});
	overlay->zoomOut->addOnClickHandler([](W_BUTTON&) {
		kf_Zoom(1)();
	});

	overlay->setCalcLayout(LAMBDA_CALCLAYOUT_SIMPLE({
		auto psOverlay = std::dynamic_pointer_cast<TouchControlsOverlay>(psWidget->shared_from_this());
		ASSERT_OR_RETURN(, psOverlay != nullptr, "Wrong widget type?");
		const ClusterMetrics m = clusterMetrics();
		psWidget->setGeometry(static_cast<int>(screenWidth) - m.margin - m.width(), static_cast<int>(screenHeight) - m.margin - m.height(), m.width(), m.height());

		const int row2 = m.toggle + m.gap;
		const int row3 = row2 + m.toggle + m.gap;
		const int row4 = row3 + m.key + m.gap;
		const int col2 = m.key + m.gap;
		const int col3 = 2 * col2;
		psOverlay->click->setGeometry(0, 0, m.width(), m.toggle);
		psOverlay->mode->setGeometry(0, row2, m.width(), m.toggle);
		psOverlay->left->setGeometry(0, row3, m.key, m.key);
		psOverlay->up->setGeometry(col2, row3, m.key, m.key);
		psOverlay->right->setGeometry(col3, row3, m.key, m.key);
		psOverlay->zoomIn->setGeometry(0, row4, m.key, m.key);
		psOverlay->down->setGeometry(col2, row4, m.key, m.key);
		psOverlay->zoomOut->setGeometry(col3, row4, m.key, m.key);
	}));

	currentOverlay = overlay;
}

void touchControlsRemove()
{
	if (auto overlay = currentOverlay.lock())
	{
		widgDelete(overlay.get());
	}
	currentOverlay.reset();
}

TouchControlsHeld touchControlsGetHeld()
{
	TouchControlsHeld held;
	if (auto overlay = currentOverlay.lock())
	{
		held.leftRight = (isHeld(overlay->right) ? 1 : 0) - (isHeld(overlay->left) ? 1 : 0);
		held.upDown = (isHeld(overlay->up) ? 1 : 0) - (isHeld(overlay->down) ? 1 : 0);
		held.rotate = rotateMode;
	}
	return held;
}

int touchControlsRadarTop()
{
	// the same gap the radar keeps from the bottom of the screen in its usual place
	return 16;
}

#endif // defined(WZ_TOUCH_CONTROLS)
