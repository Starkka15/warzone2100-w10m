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

// Entry point for the UWP (Windows 10 Mobile) build.
//
// SDL2 has no SDL2main library for WinRT: the application supplies WinMain
// and hands SDL_main (the game's main(), renamed by SDL_main.h) to
// SDL_WinRTRunApp, which creates the CoreWindow and runs the game on it.
// SDL's sample entry file gets its multithreaded apartment from C++/CX;
// this one asks for it directly so nothing here needs /ZW.

#include <SDL.h>
#include <SDL_main.h>

#include <windows.h>
#include <roapi.h>

int CALLBACK WinMain(HINSTANCE, HINSTANCE, LPSTR, int)
{
	const HRESULT hr = RoInitialize(RO_INIT_MULTITHREADED);
	if (FAILED(hr) && hr != RPC_E_CHANGED_MODE)
	{
		return 1;
	}
	return SDL_WinRTRunApp(SDL_main, nullptr);
}
