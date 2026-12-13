with
     swig4ada_GUI.Bound,

     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.maps;


package body swig4ada_GUI.Hollow
is
   use
        ada.Characters.handling,
        ada.Strings.fixed,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;


   function begins_with (Text : in String;   Prefix : in String) return Boolean
   is (         Text'Length >= Prefix'Length
       and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);


   function ends_with (Text : in String;   Suffix : in String) return Boolean
   is (         Text'Length >= Suffix'Length
       and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);



   function last_Part (Name : in String;   Separator : in String) return String
   is
      Mark : constant Natural := Index (Name, Separator, Going => ada.Strings.Backward);
   begin
      return (if Mark = 0 then Name else Name (Mark + Separator'Length .. Name'Last));
   end last_Part;



   function outer_Part (Name : in String) return String
   --
   -- The package which the Name of an Ada entity is in, or "" where it has none.
   --
   is
      Dot : constant Natural := Index (Name, ".", Going => ada.Strings.Backward);
   begin
      return (if Dot = 0 then "" else Name (Name'First .. Dot - 1));
   end outer_Part;



   ---------
   --- Specs
   --

   generic
      with procedure take (Unit : in String;   Line : in String);
   procedure for_each_Line (Spec : in String);
   --
   -- Takes each line of the visible part of the Spec, without its blanks, but those of a
   -- comment, with the name of its package (the Unit).

   procedure for_each_Line (Spec : in String)
   is
      use ada.Strings.maps;

      Blanks  : constant Character_Set := to_Set (' ' & ada.Characters.latin_1.HT & ada.Characters.latin_1.CR);
      Opening : constant String        := "package ";
      Closing : constant String        := " is";

      Unit    : unbounded_String;     -- The name of the package, once its line has come.
      First   : Positive := Spec'First;
      Last    : Natural;
   begin
      while First <= Spec'Last
      loop
         Last := Index (Spec, [1 => LF], From => First);
         Last := (if Last = 0 then Spec'Last else Last - 1);

         declare
            Line : constant String := trim (Spec (First .. Last), Blanks, Blanks);
         begin
            if begins_with (Line, "--")
            then
               null;

            elsif Unit = ""
            then
               if         Line'Length > Opening'Length + Closing'Length
                 and then begins_with (Line, Opening)
                 and then ends_with   (Line, Closing)
               then
                  Unit := to_unbounded_String (Line (Line'First + Opening'Length .. Line'Last - Closing'Length));
               end if;

            elsif Line = "private"
            then
               exit;

            else
               take (to_String (Unit), Line);
            end if;
         end;

         First := Last + 2;
      end loop;
   end for_each_Line;



   function subprogram_Name (Line : in String) return String
   --
   -- That which the Line declares, or "" when it does not begin a subprogram: 'overriding' may
   -- come ahead.
   --
   is
      function after (Prefix : in String) return String
      is (trim (Line (Line'First + Prefix'Length .. Line'Last), ada.Strings.Left));

   begin
      if begins_with (Line, "overriding ")
      then
         return subprogram_Name (after ("overriding "));
      end if;

      for Kind of Filenames.Vector' (["function ", "procedure "])
      loop
         if begins_with (Line, Kind)
         then
            declare
               Rest : constant String  := after (Kind);
               Last : constant Natural := Index (Rest, ada.Strings.maps.to_Set (" ;("));
            begin
               return (if Last = 0 then Rest else Rest (Rest'First .. Last - 1));
            end;
         end if;
      end loop;

      return "";
   end subprogram_Name;



   function is_Derived (Word : in String;   Name : in String) return Boolean
   --
   -- Whether the Word is the Name, or that of a type which swig4ada makes of it, as 'colour_array'
   -- and 'colour_pointer_pointer' of 'colour', both in lower case.
   --
   is
      Rest : unbounded_String;
   begin
      if not begins_with (Word, Name)
      then
         return False;
      end if;

      Rest := to_unbounded_String (Word (Word'First + Name'Length .. Word'Last));

      loop
         if Rest = ""
         then
            return True;

         elsif begins_with (to_String (Rest), "_array")
         then
            Delete (Rest, 1, 6);

         elsif begins_with (to_String (Rest), "_pointer")
         then
            Delete (Rest, 1, 8);

         else
            return False;
         end if;
      end loop;
   end is_Derived;



   function Empty_Types (Specs : in Filenames.Vector) return Empty_Vectors.Vector
   is
      Found  : Empty_Vectors.Vector;
      Result : Empty_Vectors.Vector;


      procedure find_Types (Spec : in String)
      --
      -- An enumeration, as 'type colour is ( nil);', and a record with no members, as 'type Item
      -- is', then 'record', 'null;' and 'end record;', which a class has 'tagged limited' too.
      --
      is
         Opening : constant String := "type ";
         Closing : constant String := " is ( nil);";
         Part    :          Natural := 0;     -- How many lines of an empty record have come.


         procedure take (Unit : in String;   Line : in String)
         is
         begin
            if         Line'Length > Opening'Length + Closing'Length
              and then begins_with (Line, Opening)
              and then ends_with   (Line, Closing)
            then
               Found.append (Empty_Type' (Name           => to_unbounded_String (Unit & "." & Line (Line'First + Opening'Length .. Line'Last - Closing'Length)),
                                          is_Enumeration => True,
                                          Users          => <>));
            end if;

            if         Part = 3
              and then Line = "end record;"
            then
               Found.append (Empty_Type' (Name           => to_unbounded_String (Unit & ".Item"),
                                          is_Enumeration => False,
                                          Users          => <>));
            end if;

            Part := (if    begins_with (Line, "type Item is")  then 1
                     elsif Part = 1 and then Line = "record"    then 2
                     elsif Part = 2 and then Line = "null;"     then 3
                     else                                            0);
         end take;

         procedure take_all is new for_each_Line (take);

      begin
         take_all (Spec);
      end find_Types;


      procedure find_Users (Spec : in String)
      --
      -- Of the Found types: the members of records, and the subprograms, of their parameters and
      -- results, which span lines.
      --
      is
         in_Record : Boolean := False;
         User      : unbounded_String;     -- The subprogram whose declaration has begun, until it ends, with its package,
         Profile   : unbounded_String;     -- the lines of the declaration so far,
         Depth     : Natural := 0;         -- and the parentheses of them which are open.


         procedure add_User (Name : in String;   by_Access : in Boolean;
                                                 Unit      : in String)
         --
         -- Of each Found type which the Name of an Ada type, in lower case, is or is made of.
         --
         is
            Outer : constant String := outer_Part (Name);
            Own   : constant String := last_Part  (Name, ".");
         begin
            for Each in Found.First_Index .. Found.Last_Index
            loop
               declare
                  Type_Name : constant String := to_Lower (to_String (Found (Each).Name));
                  Type_Unit : constant String := outer_Part (Type_Name);
                  is_Used   :          Boolean;
               begin
                  if to_Lower (Unit) = Type_Unit     -- Its own package, of a class which has none of its members when it is imported.
                  then
                     is_Used := False;

                  elsif Found (Each).is_Enumeration
                  then
                     is_Used :=         (        Outer = Type_Unit
                                         or else Outer = Type_Unit & ".pointers"     -- Of its pointers, as 'fann_c.Pointers.fann_errno_enum_Pointer'.
                                         or else Outer = Type_Unit & ".pointer_pointers")
                                and then is_Derived (Own, last_Part (Type_Name, "."));
                  else
                     is_Used :=         not by_Access
                                and then Outer = Type_Unit
                                and then Own in "item" | "item_array";
                  end if;

                  if is_Used
                  then
                     Filenames.add (to_String (User), To => Found.Reference (Each).Users);
                  end if;
               end;
            end loop;
         end add_User;


         procedure scan (Text : in String;   Unit : in String)
         --
         -- Adds the User to each of the Found types which the Text names, as 'm.colour', or
         -- 'standard.m.Point.Item' where the package has the name of another.
         --
         is
            Prior  : unbounded_String;     -- The word before, in lower case,
            Before : unbounded_String;     -- and the one before that, of 'access all'.
            Cursor : Positive := Text'First;
         begin
            while Cursor <= Text'Last
            loop
               if is_Alphanumeric (Text (Cursor)) or else Text (Cursor) = '_'
               then
                  declare
                     Last : Positive := Cursor;
                  begin
                     while         Last < Text'Last
                       and then (is_Alphanumeric (Text (Last + 1)) or else Text (Last + 1) in '_' | '.')
                     loop
                        Last := Last + 1;
                     end loop;

                     declare
                        Word      : constant String  := to_Lower (Text (Cursor .. Last));
                        by_Access : constant Boolean :=         Prior = "access"
                                                        or else (Before = "access" and then (Prior = "all" or else Prior = "constant"));
                     begin
                        if Index (Word, ".") /= 0
                        then
                           add_User ((if begins_with (Word, "standard.") then Word (Word'First + 9 .. Word'Last) else Word),
                                     by_Access,
                                     Unit);
                        end if;

                        Before := Prior;
                        Prior  := to_unbounded_String (Word);
                     end;

                     Cursor := Last + 1;
                  end;
               else
                  Cursor := Cursor + 1;
               end if;
            end loop;
         end scan;


         procedure add_Line (Line : in String;   Unit : in String)
         --
         -- To the Profile, which ends at a ';' outside its parentheses.
         --
         is
         begin
            append (Profile, " " & Line);

            for Each of Line
            loop
               if Each = '('
               then
                  Depth := Depth + 1;

               elsif Each = ')'
               then
                  Depth := (if Depth = 0 then 0 else Depth - 1);

               elsif     Each = ';'
                 and then Depth = 0
               then
                  scan (to_String (Profile), Unit);
                  User    := null_unbounded_String;
                  Profile := null_unbounded_String;
                  exit;
               end if;
            end loop;
         end add_Line;


         procedure take (Unit : in String;   Line : in String)
         is
         begin
            if User /= ""
            then
               add_Line (Line, Unit);

            elsif in_Record
            then
               if Line = "end record;"
               then
                  in_Record := False;

               elsif Index (Line, " : ") /= 0
               then
                  User := to_unbounded_String (Unit & "." & Line (Line'First .. Index (Line, " : ") - 1));
                  scan (Line, Unit);
                  User := null_unbounded_String;
               end if;

            elsif Line = "record"
            then
               in_Record := True;

            else
               declare
                  Name : constant String := subprogram_Name (Line);
               begin
                  if Name /= ""
                  then
                     User := to_unbounded_String (Unit & "." & Name);
                     add_Line (Line, Unit);
                  end if;
               end;
            end if;
         end take;

         procedure take_all is new for_each_Line (take);

      begin
         take_all (Spec);
      end find_Users;

   begin
      for Each of Specs
      loop
         find_Types (Each);
      end loop;

      if Found.is_Empty
      then
         return Result;
      end if;

      for Each of Specs
      loop
         find_Users (Each);
      end loop;

      for Each of Found
      loop
         if not Each.Users.is_Empty
         then
            Result.append (Each);
         end if;
      end loop;

      return Result;
   end Empty_Types;



   ------------
   --- Messages
   --

   Opening : constant String := ": The %import of ";
   Middle  : constant String := " binds ";
   Uses    : constant String := ", though the binding uses ";



   function listed (Names : in Filenames.Vector;   Most : in Positive) return String
   --
   -- As 'a, b and c', or 'a, b, c and 2 more' where there are more than Most.
   --
   is
      Count  : constant Natural := Natural (Names.Length);
      Shown  : constant Natural := Natural'Min (Count, Most);
      Result :          unbounded_String;
   begin
      for Each in 1 .. Shown
      loop
         append (Result, Names (Each));

         if        Each < Shown - 1
           or else (Each = Shown - 1 and then Count > Shown)
         then
            append (Result, ", ");

         elsif Each = Shown - 1
         then
            append (Result, " and ");
         end if;
      end loop;

      if Count > Shown
      then
         append (Result, " and" & Natural'Image (Count - Shown) & " more");
      end if;

      return to_String (Result);
   end listed;



   function Messages (Filename : in String;   Imports : in Import_Vectors.Vector;
                                              Types   : in Empty_Vectors.Vector) return String
   is
      use Declaration;

      package Sorting is new Filenames.Vectors.generic_Sorting;

      Told   : array (1 .. Types.Last_Index) of Boolean := [others => False];
      Result : unbounded_String;


      function is_Named (Ada_Name : in String;   C_Name : in String) return Boolean
      --
      -- Whether swig4ada names what C++ names C_Name, with its scopes, by the Ada_Name.
      --
      is (for some Each of Bound.cpp_Words (Ada_Name) => Each = last_Part (C_Name, "::"));


      function Own (the_Type : in Empty_Type) return String
      is (last_Part (to_String (the_Type.Name), "."));     -- Of an enumeration, or 'Item' of a record,

      function Unit (the_Type : in Empty_Type) return String
      is (last_Part (outer_Part (to_String (the_Type.Name)), "."));     -- whose package is named after its class.

   begin
      for the_Import of Imports
      loop
         declare
            the_Content : Content renames the_Import.Content;
            Named       : Filenames.Vector;     -- Each type which the header declares, as 'point with no members',
            Users       : Filenames.Vector;     -- and what uses them.


            procedure tell (Index : in Positive;   Name : in String)
            is
            begin
               Told (Index) := True;
               Named.append (Name & (if Types (Index).is_Enumeration then " with no literal but nil" else " with no members"));

               for Each of Types (Index).Users
               loop
                  Filenames.add (Each, To => Users);
               end loop;
            end tell;

         begin
            for Name of the_Content.Names (Enumerations)     -- In the order of the header.
            loop
               for Each in Told'Range
               loop
                  if         not Told (Each)
                    and then Types (Each).is_Enumeration
                    and then is_Named (Own (Types (Each)), Name)
                  then
                     tell (Each, Name);
                  end if;
               end loop;
            end loop;

            for Name of the_Content.Names (Structures)
            loop
               for Each in Told'Range
               loop
                  if         not Told (Each)
                    and then is_Named (Unit (Types (Each)), Name)
                  then
                     if Types (Each).is_Enumeration
                     then
                        tell (Each, Name & "::" & Own (Types (Each)));     -- Of the class.

                     elsif not the_Content.Empty.contains (Name)
                     then
                        tell (Each, Name);
                     end if;
                  end if;
               end loop;
            end loop;

            if not Named.is_Empty
            then
               Sorting.sort (Users);

               append (Result,   Filename & ":" & trim (the_Import.Line'Image, ada.Strings.Left)
                               & Opening & to_String (the_Import.Name) & Middle & listed (Named, Most => 3)
                               & Uses & (if Natural (Named.Length) = 1 then "it" else "them") & ": " & listed (Users, Most => 4) & "."
                               & LF);
            end if;
         end;
      end loop;

      return to_String (Result);
   end Messages;



   function imported_Name (Message : in String) return String
   is
      First : constant Natural := Index (Message, Opening);
   begin
      if First = 0
      then
         return "";
      end if;

      declare
         Start : constant Positive := First + Opening'Length;
         Last  : constant Natural  := Index (Message, Middle, From => Start);
      begin
         if        Last = 0
           or else Index (Message (Start .. Last - 1), " ") /= 0
           or else Index (Message, Uses, From => Last) = 0
         then
            return "";
         end if;

         return Message (Start .. Last - 1);
      end;
   end imported_Name;


end swig4ada_GUI.Hollow;
