with Interfaces.C;
with Ada.Text_IO;
with Ada.Strings.Fixed;
with System;

package Frame_Buffer is

   type Dimension is range 0 .. 8192;
   type Channel_Index is range 1 .. 3;

   type Pixel_Value is digits 6 range 0.0 .. 1.0;

   type Frame (Width, Height : Dimension) is limited
      record
         Data : System.Address := System.Null_Address;
         Time_Step : Positive := 1;
         Is_GPU_Resident : Boolean := False;
         Persistence : Pixel_Value := 0.999;
      end record;

   type Frame_Handle is access all Frame;

   Frame_Size_Exceeded : exception;
   GPU_Transfer_Failed : exception;
   Invalid_Dimension   : exception;

   procedure Validate_Dimensions (W, H : Dimension);

   function Create_Buffer
     (W : Dimension;
      H : Dimension) return Frame_Handle;

   procedure Sync_To_GPU (F : in out Frame);

   procedure Sync_From_GPU (F : in out Frame);

   procedure Advance_Time_Step (F : in out Frame);

end Frame_Buffer;
