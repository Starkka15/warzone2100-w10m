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
// Things a Windows app (UWP) has to ask the Windows Runtime for.

#pragma once

// The display's logical DPI: 96 at 100% scaling, 384 on a phone set to 400%.
// (SDL's WinRT video driver sizes its window in physical pixels, and does not
// implement SDL_GetDisplayDPI.) Call on the main thread.
float wzUWPGetLogicalDpi();
// The memory this app may use, in MiB (0 if unknown).
unsigned long long wzUWPGetAppMemoryLimitMiB();

// Why Direct3D dropped ANGLE's device (a DXGI_ERROR_DEVICE_* HRESULT), 0 if it did not, -1 if unknown.
long wzUWPGetGraphicsDeviceRemovedReason();

// Call once the OpenGL ES context is current (and again if it is recreated).
void wzUWPCaptureGraphicsDevice();

#include <string>
#include <vector>
// The arguments in LocalState\launch-args.txt (one per line), standing in for a command line.
std::vector<std::string> wzUWPReadLaunchArgs();

// Copies sequences.wz (the campaign videos) from the Videos library - its top folder, or a
// "Warzone 2100" folder in it - into the app's LocalState folder, if it is not there yet,
// in the background.
void wzUWPImportCampaignVideos();
// 0: has not looked yet, 1: copying, 2: copied, 3: failed, 4: there and readable, 5: no file anywhere
int wzUWPCampaignVideosImportState();
