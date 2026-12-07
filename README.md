## Home NAS + KVM Project by : Group 14  
  
## Details about the project
A home NAS that is off by default. An ESP32 wakes it on demand from a Flutter app (Wake-on-LAN, also from outside the home), checks that it is really ready, and shuts it down gracefully when idle. The ESP32 also gives remote control of the NAS computer (camera on the screen + USB keyboard/mouse, KVM), serves recently used files from a microSD cache while the NAS is asleep, and the NAS shares its files with the family as a network drive (Samba).
 
## Folder description :
* ESP32: source code for the esp side (firmware).
* Documentation: wiring diagram + basic operating instructions
* Unit Tests: tests for individual hardware components (input / output devices)
* flutter_app : dart code for our Flutter app.
* Parameters: contains description of parameters and settings that can be modified IN YOUR CODE
* Assets: link to 3D printed parts, Audio files used in this project, Fritzing file for connection diagram (FZZ format) etc

## ESP32 SDK version used in this project: 

## Arduino/ESP32 libraries used in this project:
* XXXX - version XXXXX
* XXXX - version XXXXX
* XXXX - version XXXXX

## Connection diagram:

## Project Poster:
 
This project is part of ICST - The Interdisciplinary Center for Smart Technologies, Taub Faculty of Computer Science, Technion
https://icst.cs.technion.ac.il/
