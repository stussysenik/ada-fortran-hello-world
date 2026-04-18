with Interfaces.C;
with System;

package GPU_Bridge is

   type Compute_Status is (Success, GPU_Not_Available, Kernel_Failed, Memory_Error);
   type Brush_Shape is (Circle, Soft_Circle, Airbrush, Calligraphy);

   type Brush_Parameters is
      record
         Center_X : Interfaces.C.C_float := 256.0;
         Center_Y : Interfaces.C.C_float := 256.0;
         Radius   : Interfaces.C.C_float := 20.0;
         Red      : Interfaces.C.C_float := 1.0;
         Green    : Interfaces.C.C_float := 0.5;
         Blue     : Interfaces.C.C_float := 0.2;
         Shape    : Brush_Shape := Circle;
      end record;

   procedure Initialize_GPU;

   function Is_GPU_Ready return Boolean;

   procedure Dispatch_Wave_Step
     (Field_Addr : System.Address;
      Prev_Addr  : System.Address;
      NX, NY     : Interfaces.C.int;
      DT         : Interfaces.C.C_float);

   procedure Dispatch_Brush_Stroke
     (Field_Addr : System.Address;
      Params     : Brush_Parameters;
      NX, NY     : Interfaces.C.int);

   procedure Dispatch_Chromatic_Dispersion
     (Field_Addr : System.Address;
      NX, NY     : Interfaces.C.int;
      Strength   : Interfaces.C.C_float);

   procedure Shutdown_GPU;

   GPU_Init_Failed : exception;

private

   GPU_Initialized : Boolean := False;

   pragma Import (C, Dispatch_Wave_Step, "wave_step");
   pragma Import (C, Dispatch_Brush_Stroke, "paint_brush");
   pragma Import (C, Dispatch_Chromatic_Dispersion, "chromatic_dispersion");

end GPU_Bridge;
