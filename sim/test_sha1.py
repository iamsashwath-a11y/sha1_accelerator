import cocotb
from cocotb.clock import Clock
from cocotb.triggers import Timer, RisingEdge
import hashlib

def sha1_pad_message(message: bytes) -> list:
    """
    Pure Python helper to pad a message according to the SHA-1 spec.
    Returns a list of 512-bit integers ready for the hardware bus.
    """
    # 1. Get original length in bits
    original_bit_len = len(message) * 8
    padded = bytearray(message)
    
    # 2. Append the mandatory '1' bit (0x80 byte)
    padded.append(0x80)
    
    # 3. Pad with zeros until exactly 64 bits (8 bytes) short of a 512-bit multiple
    while (len(padded) * 8) % 512 != 448:
        padded.append(0x00)
        
    # 4. Append the original length as a 64-bit big-endian integer
    padded.extend(original_bit_len.to_bytes(8, byteorder='big'))
    
    # 5. Break down the padded array into a list of 512-bit (64-byte) integer blocks
    blocks = []
    for i in range(0, len(padded), 64):
        block_bytes = padded[i:i+64]
        blocks.append(int.from_bytes(block_bytes, byteorder='big'))
        
    return blocks


async def reset_dut(dut):
    """Initialize signals and apply a clean reset pulse"""
    dut.rst_n.value = 0
    dut.start.value = 0
    dut.block_data.value = 0
    await Timer(20, unit="ns")
    dut.rst_n.value = 1
    await RisingEdge(dut.clk)


@cocotb.test()
async def test_sha1_abc_vector(dut):
    """Verify SHA-1 hardware implementation against Python's hashlib using 'abc'"""
    
    # Start a 100MHz clock (10ns period) running continuously in the background
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    
    # Run the clear/reset sequence
    await reset_dut(dut)
    
    # Test Payload: "abc"
    test_string = b"abc"
    
    # Generate Golden Reference using Python's standard library
    expected_hash_hex = hashlib.sha1(test_string).hexdigest()
    dut._log.info(f"Expected Python Hash: 0x{expected_hash_hex}")
    
    # Pad the string into 512-bit hardware blocks
    padded_blocks = sha1_pad_message(test_string)
    
    # Drive the block into the Verilog hardware core
    dut._log.info("Driving 512-bit padded block into the DUT...")
    dut.block_data.value = padded_blocks[0]  # Feed first (and only) 512-bit chunk
    
    # Trigger hardware handshake start pulse
    dut.start.value = 1
    await RisingEdge(dut.clk)
    dut.start.value = 0
    
    # Wait for the Verilog FSM to compute the 80 rounds and raise the 'ready' flag
    dut._log.info("Waiting for hardware 'ready' completion pulse...")
    
    max_cycles = 100
    cycles = 0
    while not dut.ready.value:
        await RisingEdge(dut.clk)
        cycles += 1
        if cycles > max_cycles:
            raise TimeoutError("Hardware execution hung! Ready flag never asserted.")
            
    # Sample the 160-bit register array output from the hardware pins
    actual_hash_int = int(dut.digest.value)
    actual_hash_hex = f"{actual_hash_int:040x}"  # Format to a clean 40-character hex string
    dut._log.info(f"Actual Hardware Hash: 0x{actual_hash_hex}")
    
    # Final Validation Assertion
    assert actual_hash_hex == expected_hash_hex, (
        f"Hash Mismatch!\n"
        f"Expected: {expected_hash_hex}\n"
        f"Got:      {actual_hash_hex}"
    )
    
    dut._log.info("SHA-1 single-block hardware verification passed successfully!")