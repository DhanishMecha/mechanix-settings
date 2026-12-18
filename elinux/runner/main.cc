// Copyright 2021 Sony Corporation. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <unistd.h>

#include <cstdlib>
#include <iostream>
#include <memory>
#include <string>

#include "flutter_embedder_options.h"
#include "flutter_window.h"

int main(int argc, char **argv) {
  // What follows a bare --bluetooth-send is the files to send, for Dart:
  // `mechanix_settings -s 1 --bluetooth-send a.jpg b.jpg`.
  // --bluetooth-send-service is for Dart too: it gets the files over D-Bus.
  int runner_argc = argc;
  for (int i = 1; i < argc; i++) {
    const std::string arg(argv[i]);
    if (arg == "--bluetooth-send" || arg == "--bluetooth-send-service") {
      runner_argc = i;
      break;
    }
  }

  FlutterEmbedderOptions options;
  if (!options.Parse(runner_argc, argv)) {
    return 0;
  }

  // Creates the Flutter project.
  const auto bundle_path = options.BundlePath();
  const std::wstring fl_path(bundle_path.begin(), bundle_path.end());
  flutter::DartProject project(fl_path);
  auto command_line_arguments = std::vector<std::string>();
  if (!options.BluetoothSendPath().empty()) {
    command_line_arguments.push_back("--bluetooth-send");
    command_line_arguments.push_back(options.BluetoothSendPath());
  }
  for (int i = runner_argc; i < argc; i++) {
    command_line_arguments.push_back(argv[i]);
  }
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  flutter::FlutterViewController::ViewProperties view_properties = {};
  view_properties.width = options.WindowWidth();
  view_properties.height = options.WindowHeight();
  view_properties.view_mode = options.WindowViewMode();
  view_properties.view_rotation = options.WindowRotation();
  view_properties.title = options.WindowTitle();
  view_properties.app_id = options.WindowAppID();
  view_properties.use_mouse_cursor = options.IsUseMouseCursor();
  view_properties.use_onscreen_keyboard = options.IsUseOnscreenKeyboard();
  view_properties.use_window_decoration = options.IsUseWindowDecoraation();
  view_properties.text_scale_factor = options.TextScaleFactor();
  view_properties.enable_high_contrast = options.EnableHighContrast();
  view_properties.force_scale_factor = options.IsForceScaleFactor();
  view_properties.scale_factor = options.ScaleFactor();
  view_properties.enable_vsync = options.EnableVsync();

  // The Flutter instance hosted by this window.
  FlutterWindow window(view_properties, project);
  if (!window.OnCreate()) {
    return 0;
  }

  // SystemNavigator.pop() calls exit() while the raster thread still draws;
  // cleaning up the graphics libraries then crashes it. Leave without that.
  // Registered after the window is created, so it runs before their cleanup.
  // TODO: Introspect this crash further and replace the workaround with a fix.
  std::atexit([] { _exit(EXIT_SUCCESS); });

  window.Run();
  window.OnDestroy();

  return 0;
}
