with Ada.Text_IO;
with Interfaces.C;
with System.Storage_Elements;

package body Frame_Buffer is

   procedure Validate_Dimensions (W, H : Dimension) is
   begin
      if W < 1 or H < 1 then
         raise Invalid_Dimension with "Frame dimensions must be positive";
      end if;
      if Long_Integer (W) * Long_Integer (H) > 67_108_864 then
         raise Frame_Size_Exceeded with "Frame exceeds maximum dimension";
      end if;
   end Validate_Dimensions;

   function Create_Buffer
     (W : Dimension;
      H : Dimension) return Frame_Handle is
      F : Frame_Handle;
   begin
      F := new Frame (W, H);
      F.Data := System.Null_Address;
      F.Time_Step := 1;
      F.Is_GPU_Resident := False;
      Ada.Text_IO.Put_Line ("  [FRAME] Buffer allocated: " &
        Dimension'Image (W) & "x" & Dimension'Image (H));
      return F;
   end Create_Buffer;

   procedure Sync_To_GPU (F : in out Frame) is
   begin
      if F.Is_GPU_Resident then
         raise GPU_Transfer_Failed with "Frame already on GPU";
      end if;
      F.Is_GPU_Resident := True;
      Ada.Text_IO.Put_Line ("  [FRAME] Transferred to GPU");
   end Sync_To_GPU;

   procedure Sync_From_GPU (F : in out Frame) is
   begin
      if not F.Is_GPU_Resident then
         raise GPU_Transfer_Failed with "Frame not on GPU";
      end if;
      F.Is_GPU_Resident := False;
      Ada.Text_IO.Put_Line ("  [FRAME] Transferred from GPU");
   end Sync_From_GPU;

   procedure Advance_Time_Step (F : in out Frame) is
   begin
      F.Time_Step := F.Time_Step + 1;
   end Advance_Time_Step;

end Frame_Buffer;
