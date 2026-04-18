with Ada.Text_IO;
with Ada.Integer_Text_IO;
with Ada.Numerics.Elementary_Functions;
with Interfaces.C;
with System;
with GPU_Bridge;
with Frame_Buffer;

procedure Quantel_Host is

   Canvas_Width  : constant Frame_Buffer.Dimension := 64;
   Canvas_Height : constant Frame_Buffer.Dimension := 64;
   Total_Steps   : constant Positive := 120;
   DT            : constant Interfaces.C.C_float := 1.0;

   type Pixel_Field is array (1 .. 3) of Interfaces.C.C_float;
   type Frame_Data is array (1 .. 64, 1 .. 64) of Pixel_Field;
   pragma Convention (C, Frame_Data);

   Paint  : Frame_Data := (others => (others => (0.0, 0.0, 0.0)));
   Wave   : Frame_Data := (others => (others => (0.0, 0.0, 0.0)));
   Wave_P : Frame_Data := (others => (others => (0.0, 0.0, 0.0)));

   procedure C_Wave_Step
     (Field : System.Address;
      Prev  : System.Address;
      NX    : Interfaces.C.int;
      NY    : Interfaces.C.int;
      DT    : Interfaces.C.C_float);
   pragma Import (C, C_Wave_Step, "wave_step");

   procedure C_Paint_Brush
     (Canvas : System.Address;
      CX, CY, Radius, R, G, B : Interfaces.C.C_float;
      NX, NY : Interfaces.C.int);
   pragma Import (C, C_Paint_Brush, "paint_brush");

   procedure C_Composite
     (Canvas : System.Address;
      Wave   : System.Address;
      Output : System.Address;
      NX, NY : Interfaces.C.int);
   pragma Import (C, C_Composite, "composite_frame");

   procedure C_Temporal_Decay
     (Field       : System.Address;
      Persistence : Interfaces.C.C_float;
      NX, NY      : Interfaces.C.int);
   pragma Import (C, C_Temporal_Decay, "temporal_decay");

   procedure C_Chromatic
     (Wave    : System.Address;
      NX, NY  : Interfaces.C.int;
      Strength : Interfaces.C.C_float);
   pragma Import (C, C_Chromatic, "chromatic_dispersion");

begin
   Ada.Text_IO.Put_Line ("==========================================");
   Ada.Text_IO.Put_Line ("  QUANTEL PAINTBOX - Ada Host Controller");
   Ada.Text_IO.Put_Line ("  Safe orchestration for Fortran GPU physics");
   Ada.Text_IO.Put_Line ("==========================================");
   Ada.Text_IO.New_Line;

   Frame_Buffer.Validate_Dimensions (Canvas_Width, Canvas_Height);

   Ada.Text_IO.Put_Line ("  [FRAME] Dimensions validated: " &
     Integer'Image (Integer (Canvas_Width)) & "x" &
     Integer'Image (Integer (Canvas_Height)));

   GPU_Bridge.Initialize_GPU;

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line ("  Starting physics simulation...");
   Ada.Text_IO.New_Line;

   for Step in 1 .. Total_Steps loop
      declare
         T : constant Float := Float (Step) * Float (DT);
      begin
         if Step mod 10 = 1 then
            declare
               CX : constant Interfaces.C.C_float :=
                 Interfaces.C.C_Float (32.0 + 20.0 *
                   Ada.Numerics.Elementary_Functions.Sin (T * 0.02));
               CY : constant Interfaces.C.C_float :=
                 Interfaces.C.C_Float (32.0 + 20.0 *
                   Ada.Numerics.Elementary_Functions.Cos (T * 0.03));
            begin
               C_Paint_Brush
                 (Paint'Address, CX, CY, 8.0,
                  Interfaces.C.C_Float (
                    0.9 + 0.1 * Ada.Numerics.Elementary_Functions.Sin (T * 0.01)),
                  Interfaces.C.C_Float (
                    0.3 + 0.2 * Ada.Numerics.Elementary_Functions.Sin (T * 0.02 + 2.094)),
                  Interfaces.C.C_Float (
                    0.2 + 0.3 * Ada.Numerics.Elementary_Functions.Sin (T * 0.03 + 4.189)),
                  Interfaces.C.int (Canvas_Width),
                  Interfaces.C.int (Canvas_Height));
            end;
         end if;

         if Step mod 20 = 10 then
            C_Paint_Brush
              (Paint'Address,
               Interfaces.C.C_Float (
                 32.0 + 25.0 * Ada.Numerics.Elementary_Functions.Cos (T * 0.015)),
               Interfaces.C.C_Float (
                 32.0 + 25.0 * Ada.Numerics.Elementary_Functions.Sin (T * 0.02)),
               6.0,
               0.2, 0.8, 0.9,
               Interfaces.C.int (Canvas_Width),
               Interfaces.C.int (Canvas_Height));
         end if;

         C_Wave_Step
           (Wave'Address,
            Wave_P'Address,
            Interfaces.C.int (Canvas_Width),
            Interfaces.C.int (Canvas_Height),
            DT);

         C_Temporal_Decay
           (Wave'Address, 0.995,
            Interfaces.C.int (Canvas_Width),
            Interfaces.C.int (Canvas_Height));

         if Step mod 8 = 0 then
            C_Chromatic
              (Wave'Address,
               Interfaces.C.int (Canvas_Width),
               Interfaces.C.int (Canvas_Height),
               0.03);
         end if;

         if Step mod 15 = 0 then
            Ada.Text_IO.Put_Line ("  Step" & Integer'Image (Step) &
              " | wave+paint | chromatic dispersion");
         end if;
      end;
   end loop;

   GPU_Bridge.Shutdown_GPU;

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line ("  Simulation complete.");
   Ada.Text_IO.Put_Line ("  Hello, Quantel Physics World from Ada!");

end Quantel_Host;
