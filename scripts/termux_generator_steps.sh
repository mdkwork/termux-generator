# Funktion, um den Paketnamen zu überprüfen
check_names() {
    if [[ $TERMUX_APP__PACKAGE_NAME =~ '_' ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME =~ '-' ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == package ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == package.* ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == *.package ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == *.package.* ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == in ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == in.* ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == *.in ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == *.in.* ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == is ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == is.* ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == *.is ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == *.is.* ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == as ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == as.* ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == *.as ]] || \
       [[ $TERMUX_APP__PACKAGE_NAME == *.as.* ]]
    then
        echo "[!] Package name must not contain underscores, dashes, or invalid patterns!"
        exit 2
    fi

    if [[ $TERMUX_APP__PACKAGE_NAME == *"com.termux"* ]] && \
        [[ "$TERMUX_APP__PACKAGE_NAME" != "com.termux" ]]; then
        echo "[!] Sorry, please choose a unique custom name that does not contain 'com.termux'"
        echo "(and is not an exact substring of it either) to avoid side effects."
        echo "Examples: 'com.test.termux' is OK, but 'com.termux.test' or 'com.ter' could have side effects."
        exit 2
    fi

    if [[ $ADDITIONAL_PACKAGES == *"termux-x11-nightly"* ]]; then
        echo "[!] That version of termux-x11-nightly is precompiled and"
        echo "cannot be compiled by termux-generator with any custom name inserted!"
        echo "To use termux-x11-nightly with termux-generator, just set"
        echo "'--type f-droid', then install the .apk files termux-generator builds."
        echo "A source-built and patched 'termux-x11-nightly' package is"
        echo "automatically preinstalled."
        exit 2
    fi
}

clean_docker() {
    docker container kill "$TERMUX_GENERATOR_CONTAINER_NAME" 2> /dev/null || true
    docker container rm -f "$TERMUX_GENERATOR_CONTAINER_NAME" 2>/dev/null || true
    if ! docker image rm ghcr.io/termux/package-builder 2>/dev/null; then
        echo "[*] Warning: not removing Docker package builder image for \"F-Droid\" Termux, likely because it is either not downloaded yet, or in use by other containers."
    fi
    if ! docker image rm ghcr.io/termux-play-store/package-builder 2>/dev/null; then
        echo "[*] Warning: not removing Docker package builder image for \"Google Play\" Termux, likely because it is either not downloaded yet, or in use by other containers."
    fi
}

clean_artifacts() {
    rm -rf termux* *.apk *.deb *.xz *.zip 2>/dev/null
}

# Funktion, um Repositories herunterzuladen
download() {
    if [[ "$TERMUX_APP_TYPE" == "f-droid" ]]; then
        git clone --depth 1 https://github.com/termux/termux-packages.git               termux-packages-main
        git clone --depth 1 https://github.com/termux/termux-tasker.git                 termux-apps-main/termux-tasker
        git clone --depth 1 https://github.com/termux/termux-float.git                  termux-apps-main/termux-float
        git clone --depth 1 https://github.com/termux/termux-widget.git                 termux-apps-main/termux-widget
        git clone --depth 1 https://github.com/termux/termux-api.git                    termux-apps-main/termux-api
        git clone --depth 1 https://github.com/termux/termux-boot.git                   termux-apps-main/termux-boot
        git clone --depth 1 https://github.com/termux/termux-styling.git                termux-apps-main/termux-styling
        git clone --depth 1 https://github.com/termux/termux-app.git                    termux-apps-main/termux-app
        git clone --depth 1 https://github.com/termux/termux-gui.git                    termux-apps-main/termux-gui
        # special case - for "F-Droid" Termux, it is necessary to move the termux-am-library subfolder of
        # the termux-am-library repository, which contains its actual code, into the termux-app folder,
        # where its code needs to be patched and compiled into the main "F-Droid" Termux APK
        git clone --depth 1 https://github.com/termux/termux-am-library.git             termux-apps-main/termux-am-library
        mv termux-apps-main/termux-am-library/termux-am-library/                        termux-apps-main/termux-app/termux-am-library
        rm -rf                                                                          termux-apps-main/termux-am-library/
    else
        git clone --depth 1 https://github.com/termux-play-store/termux-packages.git    termux-packages-main
        git clone --depth 1 https://github.com/termux-play-store/termux-apps.git        termux-apps-main
    fi
    git clone --depth 1 --recursive https://github.com/termux/termux-x11.git        termux-apps-main/termux-x11
}

install_plugin() {
    apply_patches "plugins/$TERMUX_GENERATOR_PLUGIN/$TERMUX_APP_TYPE-patches/bootstrap-patches" termux-packages-main
    apply_patches "plugins/$TERMUX_GENERATOR_PLUGIN/$TERMUX_APP_TYPE-patches/app-patches" termux-apps-main
}

# Funktion, um Bootstrap-Patches anzuwenden
patch_bootstraps() {
    # The reason why it is necessary to replace the name first, then patch bootstraps, but do the reverse for apps,
    # is because command-not-found must be partially unpatched back to the default TERMUX_PREFIX to build,
    # so that patch must apply after the bootstraps' name replacement has completed, but the apps contain the
    # string "com.termux" in their code in many more places than the bootstraps do, so it's easier to patch them first.
    if [[ "$TERMUX_APP__PACKAGE_NAME" != "com.termux" ]]; then
        replace_termux_name termux-packages-main "$TERMUX_APP__PACKAGE_NAME"
    fi

    apply_patches "$TERMUX_APP_TYPE-patches/bootstrap-patches" termux-packages-main

	if [[ "$TERMUX_APP__USER_PATH" != "/data/data" ]]; then
		replace_termux_user_path termux-packages-main "$TERMUX_APP__USER_PATH"
	fi

	echo "TERMUX_APP__USER_PATH=$TERMUX_APP__USER_PATH" >> termux-packages-main/scripts/properties.sh

    portable_sed_i -e "s|termux-package-builder|$TERMUX_GENERATOR_CONTAINER_NAME|g" termux-packages-main/scripts/run-docker.sh

    local bashrc="termux-packages-main/packages/bash/etc-bash.bashrc"

    if [[ -n "$ENABLE_SSH_SERVER" ]]; then
        cat <<- EOF >> "$bashrc"
            if [ ! -f "\$HOME/.termux/boot/start-sshd" ]; then
                mkdir -p "\$HOME/.termux/boot"
                echo '#!$TERMUX_APP__USER_PATH/$TERMUX_APP__PACKAGE_NAME/files/usr/bin/sh' > "\$HOME/.termux/boot/start-sshd"
                echo '. $TERMUX_APP__USER_PATH/$TERMUX_APP__PACKAGE_NAME/files/usr/etc/bash.bashrc' >> "\$HOME/.termux/boot/start-sshd"
                chmod +x "\$HOME/.termux/boot/start-sshd"
            fi
            if [ ! -f "\$HOME/.termux_authinfo" ]; then
                printf '$DEFAULT_PASSWORD\n$DEFAULT_PASSWORD' | passwd
            fi
            sshd
EOF
    fi

    cp -f "$TERMUX_GENERATOR_HOME/scripts/termux_generator_utils.sh" termux-packages-main/scripts/

    # remove packages that are severely broken in ways that corrupt
    # the container, other packages, or the boostrap second stage if they are allowed to be built
    # I keep track of these, so contact me if you think it's time to remove one from this blocklist
    rm -rf termux-packages-main/packages/swift # https://github.com/termux/termux-packages/issues/26246
    rm -rf termux-packages-main/packages/zeronet # https://github.com/termux/termux-packages/pull/25367
}

# Funktion, um die App zu patchen
patch_apps() {
    apply_patches "$TERMUX_APP_TYPE-patches/app-patches" termux-apps-main

	if [[ "$TERMUX_APP__USER_PATH" != "/data/data" ]]; then
		replace_termux_user_path termux-apps-main "$TERMUX_APP__USER_PATH"

        portable_sed_i -e "s|\!PackageUtils.isCurrentUserThePrimaryUser(activity)|false|g" \
			termux-apps-main/termux-app/app/src/main/java/com/termux/app/TermuxInstaller.java

		portable_sed_i -e "s|data/data|${TERMUX_APP__USER_PATH:1}|g" \
			termux-apps-main/termux-x11/shell-loader/companion-package.gradle
	fi

    if [[ "$TERMUX_APP__PACKAGE_NAME" != "com.termux" ]]; then
		replace_termux_name termux-apps-main "$TERMUX_APP__PACKAGE_NAME"

		migrate_termux_folder_tree termux-apps-main "$TERMUX_APP__PACKAGE_NAME"
    fi

    # Restore branded launcher labels after replace_termux_name() has rewritten
    # "Termux" and "Termux:" to the custom package name.
    if [[ -n "${TERMUX_APP__DISPLAY_NAME:-}" && "$TERMUX_APP__DISPLAY_NAME" != "Termux" ]]; then
        local display="$TERMUX_APP__DISPLAY_NAME"
        display="${display//&/\&amp;}"
        display="${display//</\&lt;}"
        display="${display//>/\&gt;}"
        display="${display//\"/\&quot;}"

        local main_strings addon suffix file candidate
        if [[ "$TERMUX_APP_TYPE" == "play-store" ]]; then
            main_strings="termux-apps-main/termux-app/src/main/res/values/strings.xml"
        else
            main_strings="termux-apps-main/termux-app/app/src/main/res/values/strings.xml"
        fi

        if [[ -f "$main_strings" ]]; then
            NAME="$display" LABEL="$display" PACKAGE="$TERMUX_APP__PACKAGE_NAME" perl -pi -e '
                s{\Q$ENV{PACKAGE}\E:}{$ENV{NAME}:}g;
                s{(<!ENTITY\s+TERMUX_APP_NAME\s+")[^"]*(">)}{${1}$ENV{NAME}${2}};
                s{(<string name="(?:app_name|application_name)">)[^<]*(</string>)}{${1}$ENV{LABEL}${2}};
            ' "$main_strings"
        fi

        for addon in termux-api termux-boot termux-float termux-gui \
                     termux-styling termux-style termux-tasker termux-widget termux-x11; do
            case "$addon" in
                termux-api)     suffix="API" ;;
                termux-boot)    suffix="Boot" ;;
                termux-float)   suffix="Float" ;;
                termux-gui)     suffix="GUI" ;;
                termux-styling) suffix="Styling" ;;
                termux-style)   suffix="Style" ;;
                termux-tasker)  suffix="Tasker" ;;
                termux-widget)  suffix="Widget" ;;
                termux-x11)     suffix="X11" ;;
            esac

            file=""
            for candidate in \
                "termux-apps-main/$addon/app/src/main/res/values/strings.xml" \
                "termux-apps-main/$addon/src/main/res/values/strings.xml" \
                "termux-apps-main/$addon/lorie/src/main/res/values/strings.xml"; do
                [[ -f "$candidate" ]] && { file="$candidate"; break; }
            done
            [[ -z "$file" ]] && continue

            NAME="$display" LABEL="$display:$suffix" PACKAGE="$TERMUX_APP__PACKAGE_NAME" perl -pi -e '
                s{\Q$ENV{PACKAGE}\E:}{$ENV{NAME}:}g;
                s{(<!ENTITY\s+TERMUX_APP_NAME\s+")[^"]*(">)}{${1}$ENV{NAME}${2}};
                s{(<!ENTITY\s+TERMUX_[A-Z0-9_]+_APP_NAME\s+")[^"]*(">)}{${1}$ENV{LABEL}${2}};
                s{(<string name="(?:app_name|application_name|lorie_app_name)">)[^<]*(</string>)}{${1}$ENV{LABEL}${2}};
            ' "$file"
        done

        # replace_termux_name() also mangles Java/Kotlin constants used for notification
        # titles and channel names (they become the package name). Restore them.
        local java_display="$TERMUX_APP__DISPLAY_NAME"
        java_display="${java_display//\\/\\\\}"
        java_display="${java_display//\"/\\\"}"

        local constants_file
        constants_file=$(find termux-apps-main/termux-app -name TermuxConstants.java -path '*/shared/termux/TermuxConstants.java' | head -n 1)
        if [[ -n "$constants_file" ]]; then
            NAME="$java_display" PACKAGE="$TERMUX_APP__PACKAGE_NAME" perl -pi -e '
                s{(TERMUX_APP_NAME\s*=\s*")[^"]*(")}{${1}$ENV{NAME}${2}};
                s{(TERMUX_(?:[A-Z0-9]+_)?APP_NAME\s*=\s*")\Q$ENV{PACKAGE}\E:([^"]*")}{$1$ENV{NAME}:$2}g;
            ' "$constants_file"
        fi

        local gui_service
        gui_service=$(find termux-apps-main/termux-gui -name GUIService.kt 2>/dev/null | head -n 1)
        if [[ -n "$gui_service" ]]; then
            NAME="$java_display" PACKAGE="$TERMUX_APP__PACKAGE_NAME" perl -pi -e '
                s{setContentTitle\("\Q$ENV{PACKAGE}\E:GUI"\)}{setContentTitle("$ENV{NAME}:GUI")}g;
            ' "$gui_service"
        fi

        local x11_app
        x11_app=$(find termux-apps-main/termux-x11 -name LorieApp.java 2>/dev/null | head -n 1)
        if [[ -n "$x11_app" ]]; then
            NAME="$java_display" PACKAGE="$TERMUX_APP__PACKAGE_NAME" perl -pi -e '
                s{setContentTitle\("\Q$ENV{PACKAGE}\E:X11"\)}{setContentTitle("$ENV{NAME}:X11")}g;
            ' "$x11_app"
        fi
    fi
}

build_termux_x11() {
    pushd termux-apps-main/termux-x11

    ./gradlew assembleDebug

    popd
}


move_termux_x11_deb() {
    pushd termux-apps-main/termux-x11

    if [[ "$TERMUX_APP_TYPE" == "f-droid" ]]; then
        local termux_x11_dest="$TERMUX_GENERATOR_HOME/termux-packages-main/output"
    else
        local termux_x11_dest="$TERMUX_GENERATOR_HOME/termux-packages-main"
    fi

    mkdir -p "$termux_x11_dest"
    mv shell-loader/build/outputs/companion/*.deb "$termux_x11_dest/termux-x11-nightly_all.deb"

    popd
}

# Funktion, um Bootstraps zu erstellen
build_bootstraps() {
    pushd termux-packages-main

    local bootstrap_script_args=""

    if [ -n "$ENABLE_SSH_SERVER" ]; then
        ADDITIONAL_PACKAGES+=",openssh"
    fi

    bootstrap_script_args+=" --add ${ADDITIONAL_PACKAGES}"

    if [[ "$TERMUX_APP_TYPE" == "f-droid" ]]; then
        local bootstrap_script="build-bootstraps.sh"
        local bootstrap_architectures="aarch64,x86_64,arm,i686"
        if [ -n "${DISABLE_BOOTSTRAP_SECOND_STAGE-}" ]; then
            bootstrap_script_args+=" --disable-bootstrap-second-stage"
        fi
    else
        local bootstrap_script="generate-bootstraps.sh"
        local bootstrap_architectures="aarch64,x86_64,arm"
        bootstrap_script_args+=" --build"
    fi

    if [ -n "${BOOTSTRAP_ARCHITECTURES}" ]; then
        bootstrap_architectures="$BOOTSTRAP_ARCHITECTURES"
    fi

    bootstrap_script_args+=" --architectures $bootstrap_architectures"

    if [[ "${CI-}" == "true" ]]; then
        scripts/free-space.sh
    fi

    # Replace symbolic link /system which is inside the termux-package-builder docker image
    # pointed to /data/data/com.termux/aosp by default
    # https://github.com/termux/termux-packages/blob/650907de80114cc53b20b181161f993e3ad0dfad/scripts/setup-ubuntu.sh#L371
    # needed for building pypy and similar packages
    scripts/run-docker.sh sudo ln -sf "$TERMUX_APP__USER_PATH/$TERMUX_APP__PACKAGE_NAME/aosp" /system

    if [[ "$TERMUX_APP_TYPE" == "f-droid" && "$TERMUX_APP__PACKAGE_NAME" == "com.retired64.termux" && $bootstrap_architectures != *","* ]]; then
        build_all_packages "$bootstrap_architectures"
    fi

    rm -rf .github/workflows/*
    sed -e "s|@TERMUX_APP__PACKAGE_NAME@|$TERMUX_APP__PACKAGE_NAME|g" \
        -e "s|@TERMUX_APP__USER_PATH@|$TERMUX_APP__USER_PATH|g" \
        -e "s|@BOOTSTRAP_BUILD_COMMAND@|scripts/$bootstrap_script $bootstrap_script_args|g" \
        "$TERMUX_GENERATOR_HOME/scripts/build-bootstraps.yml.in" \
        > .github/workflows/build-bootstraps.yml

    scripts/run-docker.sh "scripts/$bootstrap_script" $bootstrap_script_args

    popd
}

# Funktion, um Bootstraps zu kopieren
move_bootstraps() {
    if [[ "$TERMUX_APP_TYPE" == "f-droid" ]]; then
        local app_assets_dir="app/src/main/assets/"
    else
        local app_assets_dir="src/main/assets/"
    fi
    if [ -z "${DISABLE_TERMINAL}" ]; then
        mkdir -p "termux-apps-main/termux-app/$app_assets_dir"
        mv termux-packages-main/bootstrap-* "termux-apps-main/termux-app/$app_assets_dir"
        if [[ "$TERMUX_APP_TYPE" == "f-droid" ]]; then
            mv termux-packages-main/xz-* "termux-apps-main/termux-app/$app_assets_dir"
        fi
    else
        for zip in termux-packages-main/bootstrap-*; do
            mv "$zip" "$TERMUX_APP__PACKAGE_NAME-$TERMUX_APP_TYPE-$(basename $zip)"
        done
    fi
}

# Funktion, um die App zu bauen
build_apps() {
    pushd termux-apps-main

    if [[ "$TERMUX_APP_TYPE" == "f-droid" ]]; then
        if [ -z "${DISABLE_TERMINAL}" ]; then
            pushd termux-app
                ./gradlew publishReleasePublicationToMavenLocal
            popd
        fi
        for app in *; do
            if [[ "$app" == "termux-app" ]] && [[ -n "${DISABLE_TERMINAL}" ]]; then
                continue
            fi
            if [[ "$app" == "termux-tasker" ]] && [[ -n "${DISABLE_TASKER}" ]]; then
                continue
            fi
            if [[ "$app" == "termux-float" ]] && [[ -n "${DISABLE_FLOAT}" ]]; then
                continue
            fi
            if [[ "$app" == "termux-widget" ]] && [[ -n "${DISABLE_WIDGET}" ]]; then
                continue
            fi
            if [[ "$app" == "termux-api" ]] && [[ -n "${DISABLE_API}" ]]; then
                continue
            fi
            if [[ "$app" == "termux-boot" ]] && [[ -n "${DISABLE_BOOT}" ]]; then
                continue
            fi
            if [[ "$app" == "termux-styling" ]] && [[ -n "${DISABLE_STYLING}" ]]; then
                continue
            fi
            if [[ "$app" == "termux-gui" ]] && [[ -n "${DISABLE_GUI}" ]]; then
                continue
            fi
            if [[ "$app" == "termux-x11" ]]; then
                continue
            fi
            pushd "$app"
                ./gradlew assembleDebug
            popd
        done
    else
        if [[ "${CI-}" == "true" ]]; then
            export JAVA_HOME=/usr/lib/jvm/temurin-21-jdk-amd64
            sudo update-alternatives --set java "$JAVA_HOME/bin/java"
        fi
        ./gradlew assembleDebug
    fi

    popd
}

# Funktion, um die APK zu kopieren
move_apks() {
    if [[ "$TERMUX_APP_TYPE" == "f-droid" ]]; then
        local build_dir="app/build/outputs/apk/debug"
    else
        local build_dir="build/outputs/apk/debug"
    fi

    if [ -z "${DISABLE_X11}" ]; then
        for apk in termux-apps-main/termux-x11/lorie-app/build/outputs/apk/*/debug/*.apk; do
            mv "$apk" "$TERMUX_APP__PACKAGE_NAME-$TERMUX_APP_TYPE-$(basename $apk)"
        done
    fi

    if [[ -z "${DISABLE_TERMINAL}" ]] || \
        [[ -z "${DISABLE_TASKER}" ]] || \
        [[ -z "${DISABLE_FLOAT}" ]] || \
        [[ -z "${DISABLE_WIDGET}" ]] || \
        [[ -z "${DISABLE_API}" ]] || \
        [[ -z "${DISABLE_BOOT}" ]] || \
        [[ -z "${DISABLE_STYLING}" ]] || \
        [[ -z "${DISABLE_GUI}" ]]; then
        for apk in termux-apps-main/*/"$build_dir"/*.apk; do
            mv "$apk" "$TERMUX_APP__PACKAGE_NAME-$TERMUX_APP_TYPE-$(basename $apk)"
        done
    fi
}
