# Synthesize, place-and-route, and export a fabric+eNVM bitstream.
# Run after build.tcl (which already set_root), in a new Libero process.
# Prefer targets/maker/build.ps1, which also compiles the Cortex-M3 firmware first.
set script_path [file normalize [info script]]
if {$script_path eq ""} {
    set script_path {C:/Work/src/open-space-hdl/reference-systems/systems/spw_adaptor/targets/maker/tcl/par.tcl}
}
set maker_dir [file normalize [file join [file dirname $script_path] ..]]
set system_dir [file normalize [file join $maker_dir .. ..]]
set root [file normalize [file join $system_dir .. ..]]
set prjx [file join $root libero_out spw_adaptor spw_adaptor.prjx]
if {![file exists $prjx]} {
    error "project not found: $prjx"
}
open_project -file [string map {\\ /} [file normalize $prjx]]
# Reinstate root in this Libero process (create-session set_root does not always stick).
set_root -module {spw_adapter_top::work}

set pdc_eth [string map {\\ /} [file normalize [file join $maker_dir constr spw_adapter_maker_eth.pdc]]]
set pdc_board [string map {\\ /} [file normalize [file join $maker_dir constr spw_adapter_maker_board.pdc]]]
organize_tool_files -tool {PLACEROUTE} -file $pdc_eth -file $pdc_board \
    -module {spw_adapter_top::work} -input_type {constraint}

puts "SYNTHESIZE..."
run_tool -name {SYNTHESIZE}
puts "PLACEROUTE..."
run_tool -name {PLACEROUTE}
puts "VERIFYTIMING..."
run_tool -name {VERIFYTIMING}

puts "GENERATEPROGRAMMINGDATA..."
run_tool -name {GENERATEPROGRAMMINGDATA}

puts "GENERATEPROGRAMMINGFILE (FABRIC + ENVM)..."
configure_tool -name {GENERATEPROGRAMMINGFILE} \
    -params {program_fabric:true} \
    -params {program_security:false} \
    -params {program_envm:true}
run_tool -name {GENERATEPROGRAMMINGFILE}

set export_dir [string map {\\ /} [file normalize [file join $root libero_out spw_adaptor export]]]
file mkdir $export_dir
puts "EXPORT BITSTREAM -> $export_dir ..."
# M2S010 does not support UEK3; omit all UEKx args.
export_bitstream_file \
    -file_name {spw_adapter_top} \
    -export_dir $export_dir \
    -format {STP DAT PPD} \
    -trusted_facility_file {1} \
    -trusted_facility_file_components {FABRIC ENVM} \
    -master_file {0} \
    -encrypted_uek1_file {0} \
    -encrypted_uek2_file {0}

save_project
puts "Bitstream export complete: $export_dir"
puts "P&R + bitstream complete for $prjx"
