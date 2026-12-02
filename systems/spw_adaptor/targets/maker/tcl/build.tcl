# Creates the Libero project for the Digi-Key SmartFusion2 Maker Board
# (M2S010-TQ144, commercial — matches M2S010-MKR-KIT). The root is the
# SmartDesign spw_adapter_top, which instantiates the exported MSS spw_adapter_MSS.
# Project: <repo>/libero_out/spw_adaptor
#
# Usage, from anywhere, with Libero 2026.1:
#   libero.exe -batch SCRIPT:<this file>
# Running it again deletes the project directory and creates it again.

set script_path [file normalize [info script]]
if {$script_path eq ""} {
    set script_path {C:/Work/src/open-space-hdl/reference-systems/systems/spw_adaptor/targets/maker/tcl/build.tcl}
}
set target_dir [file normalize [file join [file dirname $script_path] ..]]
set system_dir [file normalize [file join $target_dir .. ..]]
set root [file normalize [file join $system_dir .. ..]]
set out [file join $root libero_out spw_adaptor]
set name spw_adaptor

proc rs_fwd {path} {
    return [string map {\\ /} [file normalize $path]]
}

if {[file exists $out]} {
    file delete -force $out
}

new_project \
    -location [rs_fwd $out] \
    -name $name \
    -project_description {spw_adaptor on the Digi-Key SmartFusion2 Maker Board} \
    -block_mode 0 \
    -standalone_peripheral_initialization 0 \
    -instantiate_in_smartdesign 1 \
    -ondemand_build_dh 1 \
    -hdl {VHDL} \
    -family {SmartFusion2} \
    -die {M2S010} \
    -package {144 TQ} \
    -speed {STD} \
    -die_voltage {1.2} \
    -part_range {COM} \
    -adv_options {IO_DEFT_STD:LVCMOS 2.5V} \
    -adv_options {RESTRICTPROBEPINS:0} \
    -adv_options {RESTRICTSPIPINS:0} \
    -adv_options {TEMPR:COM} \
    -adv_options {UNUSED_MSS_IO_RESISTOR_PULL:None} \
    -adv_options {VCCI_1.2_VOLTR:COM} \
    -adv_options {VCCI_1.5_VOLTR:COM} \
    -adv_options {VCCI_1.8_VOLTR:COM} \
    -adv_options {VCCI_2.5_VOLTR:COM} \
    -adv_options {VCCI_3.3_VOLTR:COM} \
    -adv_options {VOLTR:COM}

project_settings -vhdl_mode "VHDL_2008"

# Compile order exported by the Composer: "file <library> <path>", paths of a source relative to cores/.
# OpenRMAP and OpenSPP are not part of this adapter.
proc rs_link_compile_order {order_file sources_root} {
    set order_file [file normalize $order_file]
    set sources_root [file normalize $sources_root]
    set base [file dirname $order_file]
    set fh [open $order_file r]
    set lines [split [read $fh] \n]
    close $fh
    set sources {}
    set libraries [dict create]
    foreach line [lrange $lines 1 end] {
        set line [string trim $line]
        if {$line eq "" || [string index $line 0] eq "#"} { continue }
        set words [regexp -all -inline {\S+} $line]
        switch -- [lindex $words 0] {
            source {
                lappend sources [lindex $words 1]
            }
            file {
                lassign $words - library rel
                if {$library in {openrmap openspp spw_packet}} { continue }
                if {[lindex [file split $rel] 0] in $sources} {
                    set path [file join $sources_root $rel]
                } else {
                    set path [file join $base $rel]
                }
                if {![file exists $path]} { error "missing source $path" }
                dict lappend libraries $library $path
            }
        }
    }
    dict for {library paths} $libraries {
        if {$library ne "work"} {
            add_library -library $library
        }
        foreach path $paths {
            create_links -convert_EDN_to_HDL 0 -library $library -hdl_source [rs_fwd $path]
        }
        puts "Linked [llength $paths] files into $library"
    }
}

set packet_system [file join $root systems spw_packet]
rs_link_compile_order \
    [file join $packet_system hdl spw_packet_compile_order.txt] \
    [file join $root cores]

# spw_adapter_main is the shared AXI4-Lite slave. ahbl_to_axilite sits on FIC_0.
# maker_eth_strap is this board only.
create_links -convert_EDN_to_HDL 0 -library {work} \
    -hdl_source [rs_fwd [file join $system_dir hdl spw_adapter_main.vhd]]
create_links -convert_EDN_to_HDL 0 -library {work} \
    -hdl_source [rs_fwd [file join $system_dir hdl ahbl_to_axilite.vhd]]
create_links -convert_EDN_to_HDL 0 -library {work} \
    -hdl_source [rs_fwd [file join $target_dir src maker_eth_strap.vhd]]
build_design_hierarchy
create_hdl_core \
    -file [rs_fwd [file join $system_dir hdl spw_adapter_main.vhd]] \
    -module {spw_adapter_main} \
    -library {work} \
    -package {}
create_hdl_core \
    -file [rs_fwd [file join $system_dir hdl ahbl_to_axilite.vhd]] \
    -module {ahbl_to_axilite} \
    -library {work} \
    -package {}
create_hdl_core \
    -file [rs_fwd [file join $target_dir src maker_eth_strap.vhd]] \
    -module {maker_eth_strap} \
    -library {work} \
    -package {}

set comp [file join [file dirname $script_path] components]
source [file join $comp spw_adapter_MSS.tcl]
build_design_hierarchy
source [file join $comp spw_adapter_top.tcl]
build_design_hierarchy
set_root -module {spw_adapter_top::work}

set pdc_eth [rs_fwd [file join $target_dir constr spw_adapter_maker_eth.pdc]]
set pdc_board [rs_fwd [file join $target_dir constr spw_adapter_maker_board.pdc]]
create_links -convert_EDN_to_HDL 0 -io_pdc $pdc_eth -io_pdc $pdc_board
organize_tool_files -tool {PLACEROUTE} -file $pdc_eth -file $pdc_board \
    -module {spw_adapter_top::work} -input_type {constraint}

save_project
puts "Project created at $out (root=spw_adapter_top::work)"
puts "Next: libero.exe -batch SCRIPT:.../tcl/par.tcl  (or run targets/maker/build.ps1)"
