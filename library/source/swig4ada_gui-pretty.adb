with
     swig4ada_GUI.Generator,

     GNAT.OS_Lib,

     System.Multiprocessors,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI.Pretty
is
   use
        ada.Characters.latin_1,
        ada.Strings.fixed,
        ada.Strings.unbounded;



   function on_Path (Program : in String) return Boolean
   is
      use GNAT.OS_Lib;

      Found  :          GNAT.OS_Lib.String_Access := Locate_Exec_On_Path (Program);
      Result : constant Boolean                   := Found /= null;
   begin
      free (Found);
      return Result;
   end on_Path;



   function first_on_Path (Programs : in Filenames.Vector) return String
   is
   begin
      for Each of Programs
      loop
         if on_Path (Each)
         then
            return Each;
         end if;
      end loop;

      return "";
   end first_on_Path;



   function ada_Printer return String
   is (first_on_Path (["gnatpp", "gnatformat"]));



   function c_Printer (is_CPP : in Boolean) return String
   is (if is_CPP then first_on_Path (["clang-format", "astyle"])
                 else first_on_Path (["clang-format", "astyle", "indent"]));     -- GNU's 'indent' reads C alone.



   function Kind_of (Program : in String) return String
   --
   -- Its simple name, by which its switches are known.
   --
   is (if Program = "" then "" else ada.Directories.simple_Name (Program));



   function ada_Words (Program : in String) return String
   --
   -- Those of the Program which lay out the files given after them, or "" where it is not
   -- known.
   --
   is
      Kind : constant String := Kind_of (Program);
   begin
      if    Kind = "gnatpp"     then   return Program & " -q -k --syntax-only";     -- Keeps going after a file which it can not read.
      elsif Kind = "gnatformat" then   return Program & " --no-project -k";
      else                             return "";
      end if;
   end ada_Words;



   function c_Words (Program : in String) return String
   --
   -- Those which lay out the wrapper, whose name is '$w' to the shell, or "" where the Program
   -- is not known.
   --
   is
      Kind : constant String := Kind_of (Program);
   begin
      if    Kind = "clang-format" then   return Program & " -i --sort-includes=false ""$w""";
      elsif Kind = "astyle"       then   return Program & " -q -n ""$w""";                       -- '-n' keeps no copy of the file.
      elsif Kind = "indent"       then   return Program & " -st ""$w"" > ""$w.pp"" && mv -f ""$w.pp"" ""$w"" || { rm -f ""$w.pp""; exit 1; }";     -- As it keeps a copy when it lays out a file in place.
      else                               return "";
      end if;
   end c_Words;



   function Command (Units       : in Filenames.Vector;
                     Wrapper     : in String;
                     ada_Program : in String;
                     c_Program   : in String) return String
   is
      use Generator;

      for_Ada : constant String  := (if Units.is_Empty then "" else ada_Words (ada_Program));
      for_C   : constant String  := (if Wrapper = ""   then "" else c_Words   (c_Program));

      Count   : constant Natural := Natural (Units.Length);
      Runs    : constant Natural := Natural'Max (1, Natural'Min (Count, Natural (System.Multiprocessors.Number_of_CPUs)));
      Size    : constant Natural := (Count + Runs - 1) / Runs;     -- The most files of a run.

      in_Runs : constant String  := "printf ""%s\0"" ""$@"" | xargs -0 -n" & Size'Image & " -P" & Runs'Image & " " & for_Ada;
      Script  :          unbounded_String;
      Line    :          unbounded_String;
   begin
      if for_Ada = "" and for_C = ""
      then
         return "";
      end if;

      -- The script is given the wrapper and then the units, so that a name of any length or
      -- spelling is but a word to the shell.
      --
      if    for_C = ""   then   Script := to_unbounded_String ("shift; " & in_Runs);
      elsif for_Ada = "" then   Script := to_unbounded_String ("w=$1; " & for_C);
      else                      Script := to_unbounded_String (  "w=$1; shift; ( " & for_C & " ) & c=$!; "
                                                               & in_Runs & "; a=$?; wait $c && [ $a = 0 ]");
      end if;

      Line := to_unbounded_String ("sh -c '" & to_String (Script) & "' pretty " & to_Option (Wrapper));

      if for_Ada /= ""
      then
         for Each of Units
         loop
            append (Line, " " & to_Option (Each));
         end loop;
      end if;

      return to_String (Line);
   end Command;



   function Printers (Units       : in Filenames.Vector;
                      Wrapper     : in String;
                      ada_Program : in String;
                      c_Program   : in String) return String
   is
      has_Specs  : constant Boolean := (for some Each of Units => ada.Directories.Extension (Each) = "ads");
      has_Bodies : constant Boolean := (for some Each of Units => ada.Directories.Extension (Each) /= "ads");

      Units_are  : constant String  := (if    has_Specs and has_Bodies then "the specs and bodies"
                                        elsif has_Bodies               then "the bodies"
                                        else                                "the specs");

      for_Ada    : constant String  := (if Units.is_Empty or else ada_Words (ada_Program) = "" then ""
                                        else Units_are & " by " & Kind_of (ada_Program));
      for_C      : constant String  := (if Wrapper = "" or else c_Words (c_Program) = "" then ""
                                        else "the wrapper by " & Kind_of (c_Program));
   begin
      if    for_Ada = "" then   return for_C;
      elsif for_C   = "" then   return for_Ada;
      else                      return for_Ada & " and " & for_C;
      end if;
   end Printers;



   function Report (Output : in String) return String
   is
      Result : unbounded_String;
      First  : Positive := Output'First;
      Last   : Natural;
   begin
      while First <= Output'Last
      loop
         Last := Index (Output, [1 => LF], From => First);
         Last := (if Last = 0 then Output'Last else Last - 1);

         declare
            Line : constant String := Trim (Output (First .. Last), ada.Strings.Both);
         begin
            if         Line /= ""
              and then Line /= "-----"
              and then Index (Line, "Info: AdaCore provides a new formatter GNATformat") /= Line'First
            then
               append (Result, "Pretty printing: " & Line & LF);
            end if;
         end;

         First := Last + 2;
      end loop;

      return to_String (Result);
   end Report;


end swig4ada_GUI.Pretty;
