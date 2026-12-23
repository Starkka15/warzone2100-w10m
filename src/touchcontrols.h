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
 *  On-screen controls for playing with a touchscreen alone (WZ_TOUCH_CONTROLS).
 *
 *  A touch is a left mouse click and nothing else, so the things a mouse and keyboard do
 *  besides that get buttons - the layout of the Warzone 2100 port for the HP TouchPad,
 *  one cluster in the bottom right:
 *
 *      [ LEFT CLICK / RIGHT CLICK ]     which of the two a tap on the map is
 *      [    SCROLL   /   ROTATE   ]     what the arrows do
 *      [ < ]    [ ^ ]    [ > ]
 *      [ + ]    [ v ]    [ - ]          + and - zoom
 *
 *  The radar moves to the top right to make room (see radar.cpp), and the in-game options
 *  button from there to the top left (see hci.cpp).
 */

#ifndef __INCLUDED_SRC_TOUCHCONTROLS_H__
#define __INCLUDED_SRC_TOUCHCONTROLS_H__

#if defined(WZ_TOUCH_CONTROLS)

/// Adds the controls to the in-game screen (does nothing if they are there). Goes with the reticule.
void touchControlsAdd();
/// Removes them.
void touchControlsRemove();

/// What the arrow buttons that are held down ask for, this frame.
struct TouchControlsHeld
{
	int leftRight = 0; ///< -1 left, 1 right
	int upDown = 0;    ///< -1 down, 1 up
	bool rotate = false; ///< the arrows turn and tilt the camera, instead of scrolling the map
};
TouchControlsHeld touchControlsGetHeld();

/// How far below the top of the screen the radar starts.
int touchControlsRadarTop();

#endif // defined(WZ_TOUCH_CONTROLS)

#endif // __INCLUDED_SRC_TOUCHCONTROLS_H__
