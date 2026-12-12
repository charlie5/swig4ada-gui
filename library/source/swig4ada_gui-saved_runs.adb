with
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.environment_Variables,
     ada.Strings.fixed,
     ada.Strings.Hash;


package body swig4ada_GUI.saved_Runs
is
   use
        ada.Characters.latin_1,
        ada.Directories;



   function Folder return String
   is
      use ada.environment_Variables;

      Cache : constant String := Value ("XDG_CACHE_HOME", Default => "");
   begin
      if Cache /= ""
      then   return Cache          & "/swig4ada_gui/runs";
      else   return Value ("HOME") & "/.cache/swig4ada_gui/runs";
      end if;
   end Folder;



   function Filename (of_File : in String;   Kind : in String) return String
   is
      Hash : constant String := ada.Strings.fixed.Trim (ada.Strings.Hash (of_File)'Image, ada.Strings.Left);
   begin
      return Folder & "/" & Hash & "." & Kind;
   end Filename;



   function load (of_File : in String;   Kind : in String) return String
   --
   -- The text which is kept of the file, after the line of its name, which it begins with, or
   -- empty where none is kept.
   --
   is
      Name : constant String := Filename (of_File, Kind);
   begin
      if not exists (Name)
      then
         return "";
      end if;

      declare
         Text : constant String  := text_File.load (Name);
         Last : constant Natural := ada.Strings.fixed.Index (Text, [1 => LF]);
      begin
         if        Last = 0
           or else Text (Text'First .. Last - 1) /= of_File     -- Another file of the same hash.
         then
            return "";
         end if;

         return Text;
      end;
   end load;



   function after_Name (Text : in String) return String
   --
   -- Less the line of the name, as load gives it.
   --
   is (Text (ada.Strings.fixed.Index (Text, [1 => LF]) + 1 .. Text'Last));



   procedure save (Text : in String;   of_File : in String;   Kind : in String)
   is
   begin
      create_Path    (Folder);
      text_File.save (Filename (of_File, Kind),   of_File & LF & Text);
   end save;



   procedure forget (of_File : in String;   Kind : in String)
   is
      Name : constant String := Filename (of_File, Kind);
   begin
      if exists (Name)
      then
         delete_File (Name);
      end if;
   end forget;



   function Warnings (of_File : in String) return Message.Tally
   is
      Text : constant String := load (of_File, "warnings");
   begin
      if Text = ""
      then   return Message.no_Tally;
      else   return Message.to_Tally (after_Name (Text));
      end if;
   end Warnings;



   procedure Warnings_are (Now : in Message.Tally;   for_File : in String)
   is
      use type Message.Tally;
   begin
      if Now = Message.no_Tally
      then   forget (for_File, "warnings");
      else   save   (Message.Image (Now),   of_File => for_File,   Kind => "warnings");
      end if;
   end Warnings_are;



   function Subprograms (of_File : in String) return Bound.Set
   is
      Text : constant String := load (of_File, "subprograms");
   begin
      if Text = ""
      then   return Bound.no_Set;
      else   return Bound.to_Set (after_Name (Text));
      end if;
   end Subprograms;



   procedure Subprograms_are (Now : in Bound.Set;   for_File : in String)
   is
      use type Bound.Set;
   begin
      if Now = Bound.no_Set
      then   forget (for_File, "subprograms");
      else   save   (Bound.Image (Now),   of_File => for_File,   Kind => "subprograms");
      end if;
   end Subprograms_are;


end swig4ada_GUI.saved_Runs;
