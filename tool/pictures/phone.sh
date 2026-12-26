#!/bin/bash
# Makes and starts the virtual phone. $1: where to log.
set -e
export ANDROID_AVD_HOME=$HOME/.android/avd PATH=$PATH:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator
mkdir -p "$ANDROID_AVD_HOME"
IMG='system-images;android-34;google_apis;x86_64'
S=$ANDROID_HOME/cmdline-tools/latest/bin
$S/sdkmanager emulator platform-tools "$IMG" < /dev/null > "$1/sdk.log" 2>&1
echo no | $S/avdmanager create avd --force -n phone -k "$IMG" -d pixel_7 > "$1/avd.log" 2>&1
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm.rules
sudo udevadm control --reload-rules && sudo udevadm trigger --name-match=kvm
sleep 1; ls -l /dev/kvm "$ANDROID_AVD_HOME"
nohup emulator -avd phone -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 4096 -cores 4 > "$1/emulator.log" 2>&1 &
timeout 240 adb wait-for-device shell 'while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 2; done' || { tail -40 "$1/emulator.log"; exit 1; }
adb root && sleep 3 && timeout 60 adb wait-for-device  # to set the clock
echo booted
