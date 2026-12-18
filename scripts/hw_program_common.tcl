# =====================================================================
# hw_program_common.tcl -- shared "connect hw_server + program one bit"
#   sourced by scripts\program.tcl, smoke\program_smoke.tcl,
#   smoke\program_smoke_led.tcl, smoke\program_smoke_led.tcl ...
#
#   The bare sequence
#       open_hw_manager; connect_hw_server; open_hw_target
#   dies with the useless
#       ERROR: [Labtoolstcl 44-494] There is no active target available
#       ... Targets(s) ", jsn-tul-1234-tulA" may be locked by another hw_server
#   whenever the cable was unplugged while a long-lived hw_server still
#   remembers it (a "phantom" target -- it lives in that process' memory,
#   there is no command to delete it).
#
#   So this wrapper: checks the USB device first, and if the connect
#   still fails it kills hw_server/cs_server itself and reconnects (a
#   fresh server rescans the bus and forgets the phantom). No manual
#   "force" needed for the common case.
# =====================================================================

proc hw_env_url {} {
    if {[info exists ::env(HW_SERVER_URL)] && $::env(HW_SERVER_URL) ne ""} {
        return $::env(HW_SERVER_URL)
    }
    return "localhost:3121"
}

# Is the board's FTDI (USB-JTAG) actually enumerated right now?
# pnputil instead of the registry: no admin rights needed.
proc hw_usb_present {} {
    if {[catch {exec cmd /c pnputil /enum-devices /connected 2>@1} out]} {
        return -1
    }
    return [expr {[string first "USB Serial Converter" $out] >= 0}]
}

# Kill the servers that cache a phantom target. Fails silently when the
# process belongs to another user (then the message tells the user to
# rerun as administrator).
proc hw_kill_servers {} {
    catch {exec taskkill /F /IM hw_server.exe 2>@1}
    catch {exec taskkill /F /IM cs_server.exe 2>@1}
}

proc hw_sleep {sec} {
    # blocking sleep; Vivado batch mode has no reliable Tcl event loop
    catch {exec ping -n [expr {$sec + 1}] 127.0.0.1}
}

proc hw_die {head {err ""}} {
    puts ""
    puts "!! $head"
    if {$err ne ""} { puts "   ($err)" }
    puts ""
    puts "   checks, in order:"
    puts "     1. board powered, USB-JTAG cable plugged into this PC:"
    puts "        Device Manager must list 'USB Serial Converter A/B' + COMx"
    puts "        (the board's serial is 1234-tul)"
    puts "     2. if the cable is in but the board is not detected: unplug and"
    puts "        replug it, wait 5 s, re-run"
    puts "     3. if it still says the target is locked, kill the servers by hand"
    puts "        (administrator cmd):"
    puts "        taskkill /F /IM hw_server.exe & taskkill /F /IM cs_server.exe"
    puts ""
    catch {disconnect_hw_server}
    catch {close_hw_manager}
    exit 1
}

proc hw_program_bit {bit} {
    set url [hw_env_url]

    if {![file exists $bit]} {
        hw_die "bit file not found: $bit" "build it first: scripts\\build.bat"
    }

    set usb [hw_usb_present]
    if {$usb == 1} {
        puts "== USB-JTAG : found"
    } elseif {$usb == 0} {
        puts "== USB-JTAG : NOT found (cable unplugged / board not powered?)"
    } else {
        puts "== USB-JTAG : unknown (pnputil failed)"
    }

    puts "== connect hw_server ($url)"
    open_hw_manager

    set ok 0
    set err ""
    foreach round {1 2 3} {
        if {![catch {connect_hw_server -url $url -allow_non_jtag} err]} {
            set ok 1
            break
        }
        set err [string trim $err]
        puts "!! connect attempt $round/3 failed: $err"
        catch {disconnect_hw_server}
        if {$round == 3} { break }

        # 44-xxx = the server knows a target that is gone (phantom), or it
        # is still half-initialised (27-3733). Restarting it is the only
        # way to drop that memory, so do exactly that and try again.
        if {[string match "*44-4*" $err] || [string match "*27-3733*" $err]} {
            puts "   -> stale hw_server: killing hw_server / cs_server and retrying"
            hw_kill_servers
            hw_sleep 5
        } else {
            puts "   -> retrying in 3 s"
            hw_sleep 3
        }
    }

    if {!$ok} {
        catch {close_hw_manager}
        if {$usb == 0} {
            hw_die "no USB-JTAG device on this PC" \
                   "the cable is not plugged in, is a charge-only cable, or the board has no power"
        }
        if {[string match "*44-494*" $err]} {
            hw_die "hw_server at $url has no free JTAG target" \
                   "phantom target that survived a server restart, or another client holds the cable"
        }
        hw_die "cannot connect to hw_server at $url" $err
    }

    # a server that lost its cable still answers, with an empty target list
    catch {refresh_hw_server}

    set targets [get_hw_targets]
    if {[llength $targets] == 0} {
        hw_die "hw_server is up but sees no JTAG target" \
               "replug the cable (the server rescans USB on refresh), then re-run"
    }
    set tgt [lindex $targets 0]
    puts "== target: $tgt"
    if {[catch {open_hw_target $tgt} err]} {
        hw_die "cannot open hw_target $tgt" [string trim $err]
    }

    set dev [lindex [get_hw_devices xc7a35t_0] 0]
    if {$dev eq ""} { set dev [lindex [get_hw_devices] 0] }
    if {$dev eq ""} {
        hw_die "no FPGA device on target $tgt" "check board power and the 3.3V jumper"
    }
    puts "== device: $dev"
    current_hw_device $dev
    catch {refresh_hw_device -update_hw_probes false $dev}

    puts "== program $bit"
    set_property PROGRAM.FILE $bit $dev
    if {[catch {program_hw_devices $dev} err]} {
        hw_die "program_hw_devices failed" [string trim $err]
    }
    catch {refresh_hw_device -update_hw_probes false $dev}

    close_hw_target
    disconnect_hw_server
    close_hw_manager
    puts "== done, DONE LED (D24) should be on"
    return 0
}
