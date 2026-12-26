cmake_minimum_required(VERSION 3.16)
project(AsahiTVShell VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Multimedia Network)

qt_standard_project_setup(REQUIRES 6.4)

add_executable(asahitv-shell
    src/main.cpp
    src/appmodel.cpp
    src/appmodel.h
    src/remotebridge.cpp
    src/remotebridge.h
    src/qrprovider.cpp
    src/qrprovider.h
    src/gamepadreader.cpp
    src/gamepadreader.h
    src/mediamodel.cpp
    src/mediamodel.h
    src/systemactions.cpp
    src/systemactions.h
    src/iconprovider.cpp
    src/iconprovider.h
)

target_link_libraries(asahitv-shell
    PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
        Qt6::QuickControls2
        Qt6::Multimedia
        Qt6::Network
        pam
)

# qrencode (optional but recommended for QR pairing image)
find_library(QRENCODE_LIB qrencode)
if(QRENCODE_LIB)
    target_link_libraries(asahitv-shell PRIVATE ${QRENCODE_LIB})
    target_compile_definitions(asahitv-shell PRIVATE HAVE_QRENCODE=1)
endif()

set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE QT_RESOURCE_ALIAS Theme.qml)

qt_add_qml_module(asahitv-shell
    URI AsahiTV
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        qml/Main.qml
        qml/Theme.qml
        qml/GlassCursor.qml
        qml/components/AppTile.qml
        qml/components/TopBar.qml
        qml/components/FocusButton.qml
        qml/screens/HomeScreen.qml
        qml/screens/AppLibrary.qml
        qml/screens/MediaCenter.qml
        qml/screens/SettingsScreen.qml
        qml/screens/PairingScreen.qml
        qml/screens/PowerOverlay.qml
        qml/screens/LoginScreen.qml
        qml/screens/ControlCenter.qml
)

install(TARGETS asahitv-shell BUNDLE DESTINATION bin LIBRARY DESTINATION lib RUNTIME DESTINATION bin)
install(FILES ../packaging/asahitv.desktop DESTINATION share/applications)
