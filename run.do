if {![file exists work]} { vlib work }
vlog digital_lock_advanced.v digital_lock_advanced_tb.v
vsim -voptargs=+acc work.digital_lock_advanced_tb
add wave -r /*
run -all
wave zoom full
