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
// Compiled as C++/CX (/ZW): see lib/sdl/CMakeLists.txt

#include "uwp_helpers.h"

float wzUWPGetLogicalDpi()
{
	try
	{
		return Windows::Graphics::Display::DisplayInformation::GetForCurrentView()->LogicalDpi;
	}
	catch (Platform::Exception^)
	{
		// (not on a thread with a view)
		return 96.f;
	}
}
unsigned long long wzUWPGetAppMemoryLimitMiB()
{
	try
	{
		// what this app may use, which on a phone is well below the installed RAM
		return Windows::System::MemoryManager::AppMemoryUsageLimit / (1024ull * 1024ull);
	}
	catch (Platform::Exception^)
	{
		return 0;
	}
}

// ANGLE only reports "context lost" when Direct3D drops its device, and will not hand the
// device out afterwards - so it is fetched while the context is still good.
#include <d3d11.h>
static ID3D11Device* wzUWPGraphicsDevice = nullptr;

void wzUWPCaptureGraphicsDevice()
{
	if (wzUWPGraphicsDevice)
	{
		wzUWPGraphicsDevice->Release();
		wzUWPGraphicsDevice = nullptr;
	}
	HMODULE egl = LoadPackagedLibrary(L"libEGL.dll", 0);
	if (!egl)
	{
		return;
	}
	typedef void* (__stdcall *GetCurrentDisplayFunc)();
	typedef unsigned int (__stdcall *QueryAttribFunc)(void*, int, intptr_t*);
	auto getCurrentDisplay = reinterpret_cast<GetCurrentDisplayFunc>(GetProcAddress(egl, "eglGetCurrentDisplay"));
	auto queryDisplayAttrib = reinterpret_cast<QueryAttribFunc>(GetProcAddress(egl, "eglQueryDisplayAttribEXT"));
	auto queryDeviceAttrib = reinterpret_cast<QueryAttribFunc>(GetProcAddress(egl, "eglQueryDeviceAttribEXT"));
	if (!getCurrentDisplay || !queryDisplayAttrib || !queryDeviceAttrib)
	{
		return;
	}
	intptr_t eglDevice = 0, d3dDevice = 0;
	void* display = getCurrentDisplay();
	if (!display
		|| !queryDisplayAttrib(display, 0x322C /* EGL_DEVICE_EXT */, &eglDevice) || !eglDevice
		|| !queryDeviceAttrib(reinterpret_cast<void*>(eglDevice), 0x33A1 /* EGL_D3D11_DEVICE_ANGLE */, &d3dDevice) || !d3dDevice)
	{
		return;
	}
	wzUWPGraphicsDevice = reinterpret_cast<ID3D11Device*>(d3dDevice);
	wzUWPGraphicsDevice->AddRef();
}

long wzUWPGetGraphicsDeviceRemovedReason()
{
	return wzUWPGraphicsDevice ? static_cast<long>(wzUWPGraphicsDevice->GetDeviceRemovedReason()) : -1;
}
// An app is started without a command line. For the options the game takes there
// (--game=CAM_1A, --noshadows, ...), "launch-args.txt" in the app's LocalState folder is
// read instead: one argument per line.
#include <fstream>
std::vector<std::string> wzUWPReadLaunchArgs()
{
	std::vector<std::string> args;
	try
	{
		std::wstring path = Windows::Storage::ApplicationData::Current->LocalFolder->Path->Data();
		std::ifstream file(path + L"\\launch-args.txt");
		std::string line;
		while (std::getline(file, line))
		{
			while (!line.empty() && (line.back() == '\r' || line.back() == ' ' || line.back() == '\t'))
			{
				line.pop_back();
			}
			if (!line.empty())
			{
				args.push_back(line);
			}
		}
	}
	catch (Platform::Exception^)
	{
		// (no app data folder: not running as a packaged app)
	}
	return args;
}

// The campaign videos (sequences.wz, a separate download) belong in the app's LocalState
// folder, which nothing but the app can write to on a phone. So the file is taken from the
// Videos library, where it can be put over USB or by any file manager: "sequences.wz" there,
// or in a "Warzone 2100" folder.
// It is copied, not moved: a file that is moved keeps the permissions it had in the library,
// and the game (which opens files itself, not through the Windows Runtime) cannot read it.
// A copy that an earlier build moved in is repaired the same way.
// All of it happens on a thread of its own - the copy takes far longer than an app may take
// to start. The videos are there the next time the campaign's files are loaded.
#include <ppltasks.h>
#include <thread>
#include <atomic>
#include <cstdio>
static std::atomic<int> campaignVideosImportState{0};

void wzUWPImportCampaignVideos()
{
	std::thread worker([]() {
		using namespace Windows::Storage;
		using concurrency::create_task;
		try
		{
			StorageFolder^ local = ApplicationData::Current->LocalFolder;
			StorageFile^ source = nullptr;
			IStorageItem^ item = create_task(local->TryGetItemAsync(L"sequences.wz")).get();
			if (item != nullptr && item->IsOfType(StorageItemTypes::File))
			{
				FILE* direct = _wfopen(item->Path->Data(), L"rb");
				if (direct != nullptr)
				{
					fclose(direct);
					campaignVideosImportState = 4;
					return; // have them, and can read them
				}
				source = safe_cast<StorageFile^>(item);
			}
			else
			{
				StorageFolder^ videos = KnownFolders::VideosLibrary;
				item = create_task(videos->TryGetItemAsync(L"sequences.wz")).get();
				if (item == nullptr)
				{
					IStorageItem^ folder = create_task(videos->TryGetItemAsync(L"Warzone 2100")).get();
					if (folder != nullptr && folder->IsOfType(StorageItemTypes::Folder))
					{
						item = create_task(safe_cast<StorageFolder^>(folder)->TryGetItemAsync(L"sequences.wz")).get();
					}
				}
				if (item == nullptr || !item->IsOfType(StorageItemTypes::File))
				{
					campaignVideosImportState = 5;
					return;
				}
				source = safe_cast<StorageFile^>(item);
			}
			campaignVideosImportState = 1;
			StorageFile^ copy = create_task(source->CopyAsync(local, L"sequences.wz.part", NameCollisionOption::ReplaceExisting)).get();
			create_task(source->DeleteAsync(StorageDeleteOption::PermanentDelete)).get();
			create_task(copy->RenameAsync(L"sequences.wz", NameCollisionOption::ReplaceExisting)).get();
			campaignVideosImportState = 2;
		}
		catch (Platform::Exception^)
		{
			campaignVideosImportState = 3;
		}
	});
	worker.detach();
}

int wzUWPCampaignVideosImportState()
{
	return campaignVideosImportState;
}
