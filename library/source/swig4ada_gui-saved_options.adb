with
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Containers.indefinite_ordered_Maps,
     ada.Directories,
     ada.environment_Variables,
     ada.Strings.fixed,
     ada.Strings.maps,
     ada.Strings.unbounded;


package body swig4ada_GUI.saved_Options
is
   use
        ada.Characters.latin_1,
        ada.Directories;


   package option_Maps is new ada.Containers.indefinite_ordered_Maps (String, String);     -- From the full name of a file to its options.
   subtype option_Map  is     option_Maps.Map;


   Separators : constant ada.Strings.maps.Character_set := ada.Strings.maps.to_Set (HT & LF & CR);



   function Folder return String
   is
      use ada.environment_Variables;

      Configuration : constant String := Value ("XDG_CONFIG_HOME", Default => "");
   begin
      if Configuration /= ""
      then   return Configuration    & "/swig4ada_gui";
      else   return Value ("HOME") & "/.config/swig4ada_gui";
      end if;
   end Folder;



   function Filename (of_List : in String) return String
   is
   begin
      return Folder & "/" & of_List;
   end Filename;



   function load (the_List : in String) return option_Map
   is
      use ada.Strings.fixed;

      Result : option_Map;
   begin
      if not exists (Filename (the_List))
      then
         return Result;
      end if;

      declare
         Text  : constant String   := text_File.load (Filename (the_List));
         First :          Positive := Text'First;
         Last  :          Natural;
         Tab   :          Natural;
      begin
         while First <= Text'Last
         loop
            Last := Index (Text, [1 => LF], From => First);

            if Last = 0     -- The last line may have no line end.
            then
               Last := Text'Last + 1;
            end if;

            Tab := Index (Text (First .. Last - 1), [1 => HT]);

            if Tab /= 0
            then
               Result.include (Key      => Text (First   .. Tab  - 1),
                               new_Item => Text (Tab + 1 .. Last - 1));
            end if;

            First := Last + 1;
         end loop;
      end;

      return Result;
   end load;



   procedure save (the_Options : in option_Map;   the_List : in String)
   is
      use ada.Strings.unbounded;

      Text : unbounded_String;
   begin
      for Each in the_Options.iterate
      loop
         append (Text, option_Maps.Key (Each) & HT & option_Maps.Element (Each) & LF);
      end loop;

      create_Path    (Folder);
      text_File.save (Filename (the_List), to_String (Text));
   end save;



   function Value (of_File : in String;   in_List : in String) return String
   is
      the_Options : constant option_Map := load (in_List);
      Name        : constant String     := full_Name (of_File);
   begin
      if the_Options.contains (Name)
      then   return the_Options (Name);
      else   return "";
      end if;
   end Value;



   procedure Value_is (Now : in String;   for_File : in String;   in_List : in String)
   is
      use
           ada.Strings,
           ada.Strings.fixed,
           ada.Strings.maps;

      function Blank (From : in Character) return Character
      is
      begin
         if is_In (From, Separators)
         then   return ' ';
         else   return From;
         end if;
      end Blank;


      the_Options : option_Map      := load (in_List);     -- Afresh, since another GUI may have changed them.
      Name        : constant String := full_Name (for_File);
      new_Options : constant String := trim (translate (Now, Blank'unrestricted_Access), Both);
   begin
      if        Index (Name, Separators) /= 0
        or else new_Options = Value (for_File, in_List)
      then
         return;
      end if;

      if new_Options = ""
      then   the_Options.delete  (Name);
      else   the_Options.include (Name, new_Options);
      end if;

      save (the_Options, in_List);
   end Value_is;



   function Options (of_File : in String) return String
   is
   begin
      return Value (of_File, in_List => "options");
   end Options;



   procedure Options_are (Now : in String;   for_File : in String)
   is
   begin
      Value_is (Now, for_File, in_List => "options");
   end Options_are;



   function Libraries (of_File : in String) return String
   is
   begin
      return Value (of_File, in_List => "libraries");
   end Libraries;



   procedure Libraries_are (Now : in String;   for_File : in String)
   is
   begin
      Value_is (Now, for_File, in_List => "libraries");
   end Libraries_are;



   function Place (of_File : in String) return Search.Position
   is
   begin
      return Search.Position_of (Value (of_File, in_List => "places"));
   end Place;



   procedure Place_is (Now : in Search.Position;   for_File : in String)
   is
      use ada.Strings,
          ada.Strings.fixed;
   begin
      if Now.Line <= 1 and Now.Column <= 1
      then
         Value_is ("", for_File, in_List => "places");
      else
         Value_is (trim (Now.Line'Image, Left) & ":" & trim (Now.Column'Image, Left), for_File, in_List => "places");
      end if;
   end Place_is;



   function support_Folder return String
   is
      use ada.Strings.fixed;
   begin
      if not exists (Filename ("support"))
      then
         return "";
      end if;

      return trim (text_File.load (Filename ("support")), Separators, Separators);
   end support_Folder;



   procedure support_Folder_is (Now : in String)
   is
   begin
      create_Path    (Folder);
      text_File.save (Filename ("support"), Now & LF);
   end support_Folder_is;



   function projects_Folder return String
   is
      package Environment renames ada.environment_Variables;

      Data : constant String := Environment.Value ("XDG_DATA_HOME", Default => "");
   begin
      if Data /= ""
      then   return Data                       & "/swig4ada_gui";
      else   return Environment.Value ("HOME") & "/.local/share/swig4ada_gui";
      end if;
   end projects_Folder;



   function Zoom return Zoom_Percent
   is
      use ada.Strings.fixed;
   begin
      if not exists (Filename ("zoom"))
      then
         return 100;
      end if;

      declare
         Value : constant Integer := Integer'Value (trim (text_File.load (Filename ("zoom")), Separators, Separators));
      begin
         return (if Value in Zoom_Percent then Value else 100);
      end;

   exception
      when constraint_Error =>     -- Not a number.
         return 100;
   end Zoom;



   function Window_Layout return Layout
   is
      use ada.Strings.fixed;

      Result : Layout;
   begin
      if not exists (Filename ("layout"))
      then
         return Result;
      end if;

      declare
         Text  : constant String   := text_File.load (Filename ("layout"));
         First :          Positive := Text'First;
         Last  :          Natural;
      begin
         while First <= Text'Last
         loop
            Last := Index (Text, [1 => LF], From => First);
            Last := (if Last = 0 then Text'Last else Last - 1);

            declare
               Line  : constant String  := trim (Text (First .. Last), Separators, Separators);
               Blank : constant Natural := Index (Line, " ");
               Key   : constant String  := (if Blank = 0 then Line else Line (Line'First .. Blank - 1));
               Value : constant String  := (if Blank = 0 then ""   else trim (Line (Blank + 1 .. Line'Last), ada.Strings.Both));
            begin
               if Key = "maximized"
               then
                  Result.Maximized := Value = "true";
               elsif Key in "width" | "height" | "messages" | "source"
               then
                  begin
                     if    Key = "width"    then   Result.Width    := Natural 'Value (Value);
                     elsif Key = "height"   then   Result.Height   := Natural 'Value (Value);
                     elsif Key = "messages" then   Result.Messages := Fraction'Value (Value);
                     else                          Result.Source   := Fraction'Value (Value);
                     end if;

                  exception
                     when constraint_Error =>     -- Not a number, or out of its range.
                        null;
                  end;
               end if;
            end;

            First := Last + 2;
         end loop;
      end;

      return Result;
   end Window_Layout;



   procedure Window_Layout_is (Now : in Layout)
   is
      function Image (Number : in Natural)  return String   is (ada.Strings.fixed.trim (Number'Image, ada.Strings.Left));
      function Image (Part   : in Fraction) return String   is (ada.Strings.fixed.trim (Part  'Image, ada.Strings.Left));
   begin
      create_Path    (Folder);
      text_File.save (Filename ("layout"),   "width "     & Image (Now.Width)    & LF
                                           & "height "    & Image (Now.Height)   & LF
                                           & "maximized " & (if Now.Maximized then "true" else "false") & LF
                                           & "messages "  & Image (Now.Messages) & LF
                                           & "source "    & Image (Now.Source)   & LF);
   end Window_Layout_is;



   function recent_Files return Filenames.Vector
   is
      use ada.Strings.fixed;

      Result : Filenames.Vector;
   begin
      if not exists (Filename ("recent"))
      then
         return Result;
      end if;

      declare
         Text  : constant String := text_File.load (Filename ("recent"));
         First :          Positive := Text'First;
         Last  :          Natural;
      begin
         while First <= Text'Last
           and then Natural (Result.Length) < max_Recent
         loop
            Last := Index (Text, [1 => LF], From => First);
            Last := (if Last = 0 then Text'Last else Last - 1);

            declare
               Name : constant String := trim (Text (First .. Last), Separators, Separators);
            begin
               if         Name'Length > 0
                 and then Name (Name'First) = '/'     -- A full name, not a blank line, nor another which a damaged file may have.
               then
                  Filenames.add (Name, To => Result);
               end if;
            end;

            First := Last + 2;
         end loop;
      end;

      return Result;
   end recent_Files;



   procedure add_Recent (Name : in String)
   is
      use ada.Strings.fixed,
          ada.Strings.unbounded;

      Files : Filenames.Vector := recent_Files;
      Text  : unbounded_String;
   begin
      if        Name = ""
        or else Name (Name'First) /= '/'
        or else Index (Name, Separators) /= 0
      then
         return;
      end if;

      if Files.contains (Name)
      then
         Files.delete (Files.find_Index (Name));
      end if;

      Files.prepend (Name);

      while Natural (Files.Length) > max_Recent
      loop
         Files.delete_Last;
      end loop;

      for Each of Files
      loop
         append (Text, Each & LF);
      end loop;

      create_Path    (Folder);
      text_File.save (Filename ("recent"), to_String (Text));
   end add_Recent;



   procedure Zoom_is (Now : in Zoom_Percent)
   is
   begin
      create_Path    (Folder);
      text_File.save (Filename ("zoom"), ada.Strings.fixed.trim (Now'Image, ada.Strings.Left) & LF);
   end Zoom_is;



   function only_Chosen return Boolean
   is
      use ada.Strings.fixed;
   begin
      return          exists (Filename ("drafts"))
             and then trim (trim (text_File.load (Filename ("drafts")), Separators, Separators), ada.Strings.Both) = "only chosen";
   end only_Chosen;



   procedure only_Chosen_is (Now : in Boolean)
   is
   begin
      create_Path    (Folder);
      text_File.save (Filename ("drafts"), (if Now then "only chosen" & LF else ""));
   end only_Chosen_is;



   function pretty_Printing return Boolean
   is
      use ada.Strings.fixed;
   begin
      return        not exists (Filename ("printing"))
             or else trim (trim (text_File.load (Filename ("printing")), Separators, Separators), ada.Strings.Both) /= "off";
   end pretty_Printing;



   procedure pretty_Printing_is (Now : in Boolean)
   is
   begin
      create_Path    (Folder);
      text_File.save (Filename ("printing"), (if Now then "" else "off" & LF));
   end pretty_Printing_is;


end swig4ada_GUI.saved_Options;
