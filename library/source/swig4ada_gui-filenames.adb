with
     GNAT.OS_Lib;


package body swig4ada_GUI.Filenames
is

   procedure add (Name : in String;   To : in out Vector)
   is
   begin
      if not To.contains (Name)
      then
         To.append (Name);
      end if;
   end add;



   function absolute (Filename : in String;   Folder : in String := "") return String
   is
   begin
      return GNAT.OS_Lib.normalize_Pathname (Filename, Folder, resolve_Links => False);
   end absolute;



   function is_Within (Filename : in String;   Folder : in String) return Boolean
   is
   begin
      return         Filename'Length > Folder'Length + 1
            and then Filename (Filename'First .. Filename'First + Folder'Length) = Folder & '/';
   end is_Within;



   function from_Home (Filename : in String;   Home : in String) return String
   is
      Folder : constant String := (if Home'Length > 1 and then Home (Home'Last) = '/' then Home (Home'First .. Home'Last - 1)
                                                                                      else Home);
   begin
      if        Folder = ""     -- As every name is within it, by 'is_Within'.
        or else not is_Within (Filename, Folder)
      then
         return Filename;
      end if;

      return "~" & Filename (Filename'First + Folder'Length .. Filename'Last);
   end from_Home;



   function is_Readable (Filename : in String) return Boolean
   is
   begin
      return         GNAT.OS_Lib.is_regular_File         (Filename)
            and then GNAT.OS_Lib.is_read_accessible_File (Filename);
   end is_Readable;



   function system_Folders return Vector
   is
   begin
      return ["/usr/include", "/usr/local/include"];
   end system_Folders;


end swig4ada_GUI.Filenames;
