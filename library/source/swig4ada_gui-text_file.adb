with
     ada.Streams.Stream_IO;


package body swig4ada_GUI.text_File
is
   use ada.Streams.Stream_IO;


   function load (Filename : in String) return String
   is
      File : File_type;
   begin
      open (File, in_File, Filename);

      return Text : String (1 .. Natural (Size (File)))
      do
         String'read (Stream (File), Text);
         close (File);
      end return;

   exception
      when others =>
         if is_Open (File)
         then
            close (File);
         end if;

         raise;
   end load;



   procedure save (Filename : in String;   Text : in String)
   is
      File : File_type;
   begin
      create (File, out_File, Filename);
      String'write (Stream (File), Text);
      close  (File);

   exception
      when others =>
         if is_Open (File)
         then
            close (File);
         end if;

         raise;
   end save;


end swig4ada_GUI.text_File;
