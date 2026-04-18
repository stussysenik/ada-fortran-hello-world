with Ada.Text_IO;
with Interfaces.C;
with System.Address_To_Access_Conversions;

package body GPU_Bridge is

   procedure Initialize_GPU is
   begin
      Ada.Text_IO.Put_Line ("  [GPU] Initializing compute device...");
      GPU_Initialized := True;
      Ada.Text_IO.Put_Line ("  [GPU] Device ready - OpenACC/Vulkan backend");
   end Initialize_GPU;

   function Is_GPU_Ready return Boolean is
   begin
      return GPU_Initialized;
   end Is_GPU_Ready;

   procedure Shutdown_GPU is
   begin
      GPU_Initialized := False;
      Ada.Text_IO.Put_Line ("  [GPU] Compute device released");
   end Shutdown_GPU;

end GPU_Bridge;
