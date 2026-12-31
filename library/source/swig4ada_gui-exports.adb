with
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Calendar,
     ada.Characters.latin_1,
     ada.Directories,
     ada.IO_Exceptions,
     ada.Streams.Stream_IO,
     ada.Strings.unbounded,
     ada.Unchecked_Deallocation,
     Interfaces;


package body swig4ada_GUI.Exports
is
   use ada.Streams,
       ada.Strings.unbounded,
       Interfaces;

   type Bytes is access Stream_Element_Array;
   type Text  is access String;

   procedure free is new ada.Unchecked_Deallocation (Stream_Element_Array, Bytes);
   procedure free is new ada.Unchecked_Deallocation (String,               Text);

   bad_File : exception;

   -- Those of a library which is read, at most, as to read the 539,000 of TensorFlow's
   -- libtensorflow_framework.so takes 0.5 s in the debug mode, and LLVM's 47,600 0.04 s.
   --
   most_Symbols : constant := 100_000;



   function Value (Data   : in Stream_Element_Array;
                   First  : in Stream_Element_Offset;
                   Length : in Stream_Element_Offset) return Unsigned_64
   --
   -- That of the Length bytes from the First, the least first, as of x86_64.
   --
   is
      Result : Unsigned_64 := 0;
   begin
      for Each in reverse First .. First + Length - 1
      loop
         Result := Shift_Left (Result, 8) or Unsigned_64 (Data (Each));
      end loop;

      return Result;
   end Value;



   procedure check (File : in ada.Streams.Stream_IO.File_Type;   Offset, Size : in Unsigned_64)
   --
   -- That the File has the Size bytes from the Offset, as one which is not whole may not, and
   -- goes to the Offset.
   --
   is
      use ada.Streams.Stream_IO;
   begin
      if        Size = 0
        or else Offset + Size > Unsigned_64 (ada.Streams.Stream_IO.Size (File))
      then
         raise bad_File;
      end if;

      set_Index (File, Positive_Count (Offset + 1));
   end check;



   function read (File : in ada.Streams.Stream_IO.File_Type;   Offset, Size : in Unsigned_64) return Bytes
   --
   -- The Size bytes of the File from the Offset, which the caller frees.
   --
   is
      use ada.Streams.Stream_IO;

      Result : Bytes;
      Last   : Stream_Element_Offset;
   begin
      check (File, Offset, Size);
      Result := new Stream_Element_Array (0 .. Stream_Element_Offset (Size) - 1);
      read (File, Result.all, Last);

      if Last /= Result'Last
      then
         free (Result);
         raise bad_File;
      end if;

      return Result;
   end read;



   function read (File : in ada.Streams.Stream_IO.File_Type;   Offset, Size : in Unsigned_64) return Text
   --
   -- As text, from 1, so that a C string is at its offset after that.
   --
   is
      use ada.Streams.Stream_IO;

      Result : Text;
   begin
      check (File, Offset, Size);
      Result := new String (1 .. Natural (Size));
      String'Read (Stream (File), Result.all);     -- At once, as GNAT reads a String.
      return Result;

   exception
      when others =>
         free (Result);
         raise bad_File;
   end read;



   function plain_Name (Text : in String;   First : in Positive) return String
   --
   -- That of the symbol of the Text which begins at the First, and ends at the end of the Text
   -- or at a nul, as each of a table of the names of symbols does. Only the plain part of one
   -- of C++ is read, as the rest of it is most of it.
   --
   is
      function has_Ended (Each : in Positive) return Boolean
      is (Each > Text'Last or else Text (Each) = ada.Characters.latin_1.NUL);


      procedure next_Part (Each   : in out Positive;
                           Length :    out Natural;
                           is_Bad : in out Boolean)
      --
      -- The Length of the name of the part of the symbol which Each is at, after which Each is
      -- at its first character, else 0, as where the 'S' of a substitution, the 'I' of the
      -- arguments of a template or the 'C' of a constructor ends what is plain; is_Bad where the
      -- name would go on past the symbol.
      --
      is
      begin
         Length := 0;

         if        has_Ended (Each)
           or else Text (Each) not in '1' .. '9'
         then
            return;
         end if;

         while     not has_Ended (Each)
           and then Text (Each) in '0' .. '9'
         loop
            if Length > Text'Length
            then
               is_Bad := True;
               return;
            end if;

            Length := Length * 10 + Character'Pos (Text (Each)) - Character'Pos ('0');
            Each   := Each + 1;
         end loop;

         if        Length > Text'Last - Each + 1
           or else (for some Part in Each .. Each + Length - 1 => Text (Part) = ada.Characters.latin_1.NUL)
         then
            is_Bad := True;
            Length := 0;
         end if;
      end next_Part;


      Each      : Positive := First + 2;
      Start     : Positive;
      is_Nested : Boolean;
      is_Bad    : Boolean  := False;
      Length    : Natural;
      Total     : Natural  := 0;

   begin
      if        has_Ended (First)
        or else has_Ended (First + 1)
        or else has_Ended (First + 2)
        or else Text (First .. First + 1) /= "_Z"
      then
         Each := First;     -- Of C.

         while not has_Ended (Each)
         loop
            Each := Each + 1;
         end loop;

         return Text (First .. Each - 1);
      end if;

      is_Nested := Text (Each) = 'N';

      if is_Nested
      then
         Each := Each + 1;

         while     not has_Ended (Each)
           and then Text (Each) in 'r' | 'V' | 'K' | 'R' | 'O'     -- The qualifiers of a member function.
         loop
            Each := Each + 1;
         end loop;
      end if;

      Start := Each;

      loop     -- How long the name is, so that no more than that is made, as it is for each of 370,000 symbols.
         next_Part (Each, Length, is_Bad);
         exit when Length = 0;

         Total := Total + (if Total = 0 then 0 else 2) + Length;
         Each  := Each + Length;

         exit when not is_Nested;
      end loop;

      if is_Bad
      then
         return "";
      end if;

      declare
         Result : String (1 .. Total);     -- Each part, after a '::' but the first.
         Last   : Natural := 0;
      begin
         Each := Start;

         loop
            next_Part (Each, Length, is_Bad);
            exit when Length = 0;

            if Last > 0
            then
               Result (Last + 1 .. Last + 2) := "::";
               Last := Last + 2;
            end if;

            Result (Last + 1 .. Last + Length) := Text (Each .. Each + Length - 1);
            Last := Last + Length;
            Each := Each + Length;

            exit when not is_Nested;
         end loop;

         return Result;
      end;
   end plain_Name;



   function plain_Name (Symbol : in String) return String
   is (if Symbol = "" then "" else plain_Name (Symbol, First => Symbol'First));



   procedure for_each_Export (Library : in String;
                              Depth   : in Natural;
                              act     : not null access procedure (Name : in String))
   --
   -- Acts on each name which the Library exports, and those which those which it names do,
   -- where it is a script of the linker, but not those of a script which they name, as a loop
   -- of them would never end.
   --
   is
      use ada.Streams.Stream_IO;

      File    : File_Type;
      Head    : Stream_Element_Array (0 .. 63);
      Last    : Stream_Element_Offset;
      Table   : Bytes;
      Symbols : Bytes;
      Strings : Text;     -- The names of the Symbols, each up to a nul.


      procedure clean
      is
      begin
         free (Table);
         free (Symbols);
         free (Strings);

         if is_Open (File)
         then
            close (File);
         end if;
      end clean;


      procedure add_Named
      --
      -- Those of each library which the script names in full, as 'GROUP ( /usr/lib/libm.so.6 ...)'.
      --
      is
         use type ada.Directories.File_Size;

         Text  : constant String := (if ada.Directories.Size (Library) < 65_536 then text_File.load (Library)
                                                                                  else "");
         First : Natural := 0;
      begin
         for Each in Text'Range
         loop
            if Text (Each) in ' ' | ada.Characters.latin_1.HT | ada.Characters.latin_1.LF | ada.Characters.latin_1.CR | '(' | ')' | ','
            then
               if         First /= 0
                 and then Text (First) = '/'
               then
                  for_each_Export (Text (First .. Each - 1), Depth + 1, act);
               end if;

               First := 0;

            elsif First = 0
            then
               First := Each;
            end if;
         end loop;
      end add_Named;


   begin
      open (File, in_File, Library);
      read (File, Head, Last);

      if        Last /= Head'Last
        or else Head (0 .. 3) /= [16#7F#, Character'Pos ('E'), Character'Pos ('L'), Character'Pos ('F')]
      then
         close (File);

         if Depth = 0
         then
            add_Named;
         end if;

         return;
      end if;

      if        Head (4) /= 2     -- Of 64 bits,
        or else Head (5) /= 1     -- the least byte first.
      then
         close (File);
         return;
      end if;

      declare
         Sections_At : constant Unsigned_64 := Value (Head, 16#28#, 8);
         Entry_Size  : constant Unsigned_64 := Value (Head, 16#3A#, 2);
         Sections    : constant Unsigned_64 := Value (Head, 16#3C#, 2);
      begin
         Table := read (File, Sections_At, Entry_Size * Sections);

         for Each in 0 .. Sections - 1
         loop
            declare
               First : constant Stream_Element_Offset := Stream_Element_Offset (Each * Entry_Size);
            begin
               if Value (Table.all, First + 4, 4) = 11     -- The dynamic symbols (SHT_DYNSYM),
               then
                  if Value (Table.all, First + 32, 8) / 24 > most_Symbols
                  then
                     exit;
                  end if;

                  declare
                     Link : constant Stream_Element_Offset := Stream_Element_Offset (Value (Table.all, First + 40, 4) * Entry_Size);     -- and their names.
                  begin
                     Symbols := read (File, Value (Table.all, First + 24, 8), Value (Table.all, First + 32, 8));
                     Strings := read (File, Value (Table.all, Link  + 24, 8), Value (Table.all, Link  + 32, 8));
                  end;

                  exit;
               end if;
            end;
         end loop;
      end;

      if Symbols /= null
      then
         for Each in 0 .. Stream_Element_Offset (Symbols'Length) / 24 - 1
         loop
            declare
               First : constant Stream_Element_Offset := Each * 24;
               Kind  : constant Stream_Element        := Symbols (First + 4) mod 16;     -- Of its information.
            begin
               if         Value (Symbols.all, First + 6, 2) /= 0     -- It is defined here,
                 and then Kind in 1 | 2 | 10                         -- of a variable or a function, or one chosen as it is loaded.
               then
                  declare
                     Name : constant String := plain_Name (Strings.all, First => Natural (Value (Symbols.all, First, 4)) + 1);
                  begin
                     if Name /= ""
                     then
                        act (Name);
                     end if;
                  end;
               end if;
            end;
         end loop;
      end if;

      clean;

   exception
      when others =>
         clean;     -- As a file which can not be read exports nothing more.
   end for_each_Export;



   function Needed (Library : in String) return Filenames.Vector
   is
      use ada.Streams.Stream_IO;

      File    : File_Type;
      Head    : Stream_Element_Array (0 .. 63);
      Last    : Stream_Element_Offset;
      Table   : Bytes;
      Dynamic : Bytes;
      Strings : Text;     -- Those which the entries of the Dynamic section name, each up to a nul.
      Result  : Filenames.Vector;


      procedure clean
      is
      begin
         free (Table);
         free (Dynamic);
         free (Strings);

         if is_Open (File)
         then
            close (File);
         end if;
      end clean;

   begin
      open (File, in_File, Library);
      read (File, Head, Last);

      if        Last /= Head'Last
        or else Head (0 .. 3) /= [16#7F#, Character'Pos ('E'), Character'Pos ('L'), Character'Pos ('F')]
        or else Head (4) /= 2     -- Of 64 bits,
        or else Head (5) /= 1     -- the least byte first.
      then
         clean;
         return Result;
      end if;

      declare
         Sections_At : constant Unsigned_64 := Value (Head, 16#28#, 8);
         Entry_Size  : constant Unsigned_64 := Value (Head, 16#3A#, 2);
         Sections    : constant Unsigned_64 := Value (Head, 16#3C#, 2);
      begin
         Table := read (File, Sections_At, Entry_Size * Sections);

         for Each in 0 .. Sections - 1
         loop
            declare
               First : constant Stream_Element_Offset := Stream_Element_Offset (Each * Entry_Size);
            begin
               if Value (Table.all, First + 4, 4) = 6     -- The dynamic section (SHT_DYNAMIC),
               then
                  declare
                     Link : constant Stream_Element_Offset := Stream_Element_Offset (Value (Table.all, First + 40, 4) * Entry_Size);     -- and its strings.
                  begin
                     Dynamic := read (File, Value (Table.all, First + 24, 8), Value (Table.all, First + 32, 8));
                     Strings := read (File, Value (Table.all, Link  + 24, 8), Value (Table.all, Link  + 32, 8));
                  end;

                  exit;
               end if;
            end;
         end loop;
      end;

      if Dynamic /= null
      then
         for Each in 0 .. Stream_Element_Offset (Dynamic'Length) / 16 - 1
         loop
            declare
               Tag : constant Unsigned_64 := Value (Dynamic.all, Each * 16, 8);
            begin
               exit when Tag = 0;     -- DT_NULL, which ends them.

               if Tag = 1     -- DT_NEEDED, whose value is where its name begins among the Strings.
               then
                  declare
                     First : constant Unsigned_64 := Value (Dynamic.all, Each * 16 + 8, 8) + 1;
                     Final :          Natural;
                  begin
                     if First <= Unsigned_64 (Strings'Last)
                     then
                        Final := Natural (First);

                        while Final <= Strings'Last and then Strings (Final) /= ada.Characters.latin_1.NUL
                        loop
                           Final := Final + 1;
                        end loop;

                        Result.append (Strings (Natural (First) .. Final - 1));
                     end if;
                  end;
               end if;
            end;
         end loop;
      end if;

      clean;
      return Result;

   exception
      when others =>
         clean;     -- As a file which can not be read needs nothing more.
         return Result;
   end Needed;



   procedure add_Exports (Library : in     String;
                          Names   : in     Header.Name_Set;
                          Found   : in out Header.Name_Set;
                          Every   : in     Boolean := False)
   --
   -- Adds to the Found those of the Names, or Every name, which the Library exports.
   --
   is
      procedure add (Name : in String)
      is
      begin
         if        Every
           or else Names.contains (Name)
         then
            Found.include (Name);
         end if;
      end add;

   begin
      for_each_Export (Library, Depth => 0, act => add'Access);
   end add_Exports;



   function Exported (Names : in Header.Name_Set;   Library : in String) return Header.Name_Set
   is
   begin
      return Found : Header.Name_Set
      do
         add_Exports (Library, Names, Found);
      end return;
   end Exported;



   function Names_of (Library : in String) return Header.Name_Set
   is
   begin
      return Found : Header.Name_Set
      do
         add_Exports (Library, Header.Name_Sets.empty_Set, Found, Every => True);
      end return;
   end Names_of;



   -- The index of what the libraries of some folders export (Exporters): of each name which a
   -- library exports, a key of the hash of the name, but in its last bits, which tell the
   -- library, sorted. The 2,860,000 names of the 5,600 libraries of /usr/lib, of its folders and
   -- of /opt/cuda/lib take 23 MB.
   --
   type Key_Array   is array (Positive range <>) of Unsigned_64;
   type Keys_Access is access Key_Array;

   procedure free is new ada.Unchecked_Deallocation (Key_Array, Keys_Access);

   library_Bits  : constant                  := 16;
   Low           : constant Unsigned_64      := 2 ** library_Bits - 1;     -- The bits of the library.
   Keys          :          Keys_Access;
   Key_Count     :          Natural          := 0;
   the_Libraries :          Filenames.Vector;                              -- Each, by its number from 0 (Low),
   index_State   :          unbounded_String;                              -- and the folders, and their times, which they were read from (State_of).


   function Hash_of (Name : in String) return Unsigned_64
   --
   -- That of the Name, FNV-1a of 64 bits, less its last bits.
   --
   is
      Result : Unsigned_64 := 16#CBF2_9CE4_8422_2325#;
   begin
      for Each of Name
      loop
         Result := (Result xor Character'Pos (Each)) * 16#0000_0100_0000_01B3#;
      end loop;

      return Result and not Low;
   end Hash_of;


   function State_of (Folders : in Filenames.Vector) return String
   --
   -- Each of the Folders, with the time it was last changed, as when a library is installed.
   --
   is
      Result : unbounded_String;
      Start  : constant ada.Calendar.Time := ada.Calendar.time_Of (2000, 1, 1);
   begin
      for Each of Folders
      loop
         append (Result, Each);

         begin
            append (Result, Duration'Image (ada.Calendar."-" (ada.Directories.modification_Time (Each), Start)));
         exception
            when others =>
               null;     -- As one which is not there has none.
         end;

         append (Result, ada.Characters.latin_1.LF);
      end loop;

      return to_String (Result);
   end State_of;


   function real_Name (Name : in String) return String
   is (GNAT.OS_Lib.normalize_Pathname (Name, resolve_Links => True));


   function Libraries_in (Folders : in Filenames.Vector) return Filenames.Vector
   --
   -- Each shared library of the Folders ('lib*.so'), and then of the folders within them, each
   -- folder once by its real name, as gcc's /usr/lib/../lib, and each file once, by the
   -- shortest of its names, as /usr/lib/libtcl.so is a link to libtcl8.6.so; at most as many as
   -- most_Libraries.
   --
   is
      package Number_Maps is new ada.Containers.indefinite_ordered_Maps (String, Positive);

      most_Libraries : constant := 2 ** library_Bits;

      Result : Filenames.Vector;
      Done   : Header.Name_Set;      -- The real names of the folders read,
      Files  : Number_Maps.Map;      -- and of the files found, with their numbers in the Result.
      Within : Filenames.Vector;     -- The folders within the Folders.


      procedure add_File (Each : in ada.Directories.Directory_Entry_Type)
      is
         Name : constant String := ada.Directories.full_Name (Each);
         Real : constant String := real_Name (Name);
      begin
         if not Files.contains (Real)
         then
            if Natural (Result.Length) < most_Libraries
            then
               Result.append (Name);
               Files .insert (Real, Result.last_Index);
            end if;

         elsif ada.Directories.simple_Name (Name)'Length < ada.Directories.simple_Name (Result (Files (Real)))'Length
         then
            Result.replace_Element (Files (Real), Name);
         end if;
      end add_File;


      procedure add_Folder (Each : in ada.Directories.Directory_Entry_Type)
      is
         Name : constant String := ada.Directories.simple_Name (Each);
      begin
         if Name /= "." and then Name /= ".."
         then
            Within.append (ada.Directories.full_Name (Each));
         end if;
      end add_Folder;


      procedure read (Folder : in String;   with_Folders : in Boolean)
      --
      -- By its real name, as gcc tells /usr/lib as /usr/lib/gcc/x86_64-pc-linux-gnu/16/../../../../lib.
      --
      is
         use ada.Directories;
      begin
         if         Folder /= ""
           and then exists (Folder)
           and then Kind (Folder) = Directory
           and then not Done.contains (real_Name (Folder))
         then
            Done.insert (real_Name (Folder));
            search (real_Name (Folder), "lib*.so", [ordinary_File => True, others => False], add_File'Access);

            if with_Folders
            then
               search (real_Name (Folder), "", [Directory => True, others => False], add_Folder'Access);
            end if;
         end if;

      exception
         when ada.Directories.Name_Error | ada.Directories.Use_Error =>
            null;     -- As one which can not be read has none.
      end read;

   begin
      for Each of Folders
      loop
         read (Each, with_Folders => True);
      end loop;

      for Each of Within
      loop
         read (Each, with_Folders => False);
      end loop;

      return Result;
   end Libraries_in;


   procedure read_Index (Folders : in Filenames.Vector)
   is
      Number : Unsigned_64;


      procedure add (Name : in String)
      is
      begin
         if Key_Count = Keys'Length
         then
            declare
               Larger : constant Keys_Access := new Key_Array (1 .. 2 * Keys'Length);
            begin
               Larger (1 .. Key_Count) := Keys (1 .. Key_Count);
               free (Keys);
               Keys := Larger;
            end;
         end if;

         Key_Count        := Key_Count + 1;
         Keys (Key_Count) := Hash_of (Name) or Number;
      end add;


      Count : Natural := 0;

   begin
      free (Keys);
      the_Libraries := Libraries_in (Folders);
      Keys          := new Key_Array (1 .. 1_048_576);
      Key_Count     := 0;

      for Each in the_Libraries.first_Index .. the_Libraries.last_Index
      loop
         Number := Unsigned_64 (Each - the_Libraries.first_Index);
         for_each_Export (the_Libraries (Each), Depth => 0, act => add'Access);
      end loop;

      -- By the first bits of the hash, into buckets (a counting sort), and then each bucket by
      -- insertion, as a heap sort of the whole took half of the time. A bucket has some 44 keys,
      -- and those of a name, as '_init' of each library, come in order already.
      --
      declare
         type Bucket_Array  is array (Natural range 0 .. 2 ** 16) of Positive;
         type Buckets_Access is access Bucket_Array;

         procedure free is new ada.Unchecked_Deallocation (Bucket_Array, Buckets_Access);

         Sorted : constant Keys_Access    := new Key_Array (1 .. Key_Count);
         Starts : Buckets_Access := new Bucket_Array'(others => 1);     -- Of each bucket, where it starts in the Sorted, as the last does after them,
         Next   : Buckets_Access := new Bucket_Array;                   -- and where its next key goes.


         function Bucket_of (Key : in Unsigned_64) return Natural
         is (Natural (Shift_Right (Key, 48)));

      begin
         for Each in 1 .. Key_Count
         loop
            Starts (Bucket_of (Keys (Each)) + 1) := Starts (Bucket_of (Keys (Each)) + 1) + 1;
         end loop;

         for Each in 1 .. Starts'Last
         loop
            Starts (Each) := Starts (Each) + Starts (Each - 1) - 1;
         end loop;

         Next.all := Starts.all;

         for Each in 1 .. Key_Count
         loop
            Sorted (Next (Bucket_of (Keys (Each)))) := Keys (Each);
            Next   (Bucket_of (Keys (Each)))        := Next (Bucket_of (Keys (Each))) + 1;
         end loop;

         for Each in 0 .. Starts'Last - 1
         loop
            for Last in Starts (Each) + 1 .. Starts (Each + 1) - 1
            loop
               declare
                  Key   : constant Unsigned_64 := Sorted (Last);
                  Place :          Positive    := Last;
               begin
                  while     Place > Starts (Each)
                    and then Sorted (Place - 1) > Key
                  loop
                     Sorted (Place) := Sorted (Place - 1);
                     Place          := Place - 1;
                  end loop;

                  Sorted (Place) := Key;
               end;
            end loop;
         end loop;

         free (Keys);
         free (Starts);
         free (Next);
         Keys := Sorted;
      end;

      for Each in 1 .. Key_Count     -- Each once, as a library may export a name in several versions.
      loop
         if Count = 0 or else Keys (Each) /= Keys (Count)
         then
            Count        := Count + 1;
            Keys (Count) := Keys (Each);
         end if;
      end loop;

      Key_Count := Count;
   end read_Index;



   type archive_Entry is
      record
         Time  : ada.Calendar.Time;
         Names : Header.Name_Set;
      end record;

   package archive_Maps is new ada.Containers.indefinite_ordered_Maps (String, archive_Entry,
                                                                       "=" => "=");
   the_Archives : archive_Maps.Map;     -- Of each static library read, what it defines, and the time of the file then.


   function archived_Names (Archive : in String) return Header.Name_Set
   is
      use ada.Streams.Stream_IO;

      use type ada.Calendar.Time;

      Time : ada.Calendar.Time;


      function read_Names return Header.Name_Set
      --
      -- Those of the index of symbols of GNU's 'ar', its first member, named "/" (or "/SYM64/"
      -- of 64 bits): a count, as many offsets, each of 4 bytes (8), the greatest first, and then
      -- as many names, each ended by a nul.
      --
      is
         File   : File_Type;
         Result : Header.Name_Set;
      begin
         open (File, In_File, Archive);

         declare
            Head : Bytes := read (File, 0, 68);     -- The magic of 8, and the header of the first member, of 60.

            function Text (First, Last : in Stream_Element_Offset) return String
            is
               Result : String (1 .. Natural (Last - First + 1));
            begin
               for Each in Result'Range
               loop
                  Result (Each) := Character'Val (Head (First + Stream_Element_Offset (Each) - 1));
               end loop;

               return Result;
            end Text;

            Magic : constant String  := Text (0, 7);
            Name  : constant String  := Text (8, 23);
            Width : constant Natural := (if    Name (1 .. 2) = "/ "     then 4
                                         elsif Name (1 .. 7) = "/SYM64/" then 8
                                         else                                 0);
            Size  : Unsigned_64;
         begin
            if        Magic not in "!<arch>" & ada.Characters.latin_1.LF | "!<thin>" & ada.Characters.latin_1.LF
              or else Width = 0
            then
               free  (Head);
               close (File);
               return Result;
            end if;

            Size := Unsigned_64'Value (Text (56, 65));
            free (Head);

            declare
               Table  : Bytes := read (File, 68, Size);
               Count  : Unsigned_64 := 0;
               Cursor : Stream_Element_Offset;
               First  : Stream_Element_Offset;
            begin
               for Each in 0 .. Stream_Element_Offset (Width) - 1     -- The greatest byte first.
               loop
                  Count := Shift_Left (Count, 8) or Unsigned_64 (Table (Each));
               end loop;

               if Count > Size / Unsigned_64 (Width)
               then
                  free  (Table);
                  close (File);
                  return Result;
               end if;

               Cursor := Stream_Element_Offset (Unsigned_64 (Width) * (Count + 1));

               for Each in 1 .. Count
               loop
                  exit when Cursor > Table'Last;

                  First := Cursor;

                  while Cursor <= Table'Last and then Table (Cursor) /= 0
                  loop
                     Cursor := Cursor + 1;
                  end loop;

                  declare
                     Symbol : String (1 .. Natural (Cursor - First));
                  begin
                     for Each in Symbol'Range
                     loop
                        Symbol (Each) := Character'Val (Table (First + Stream_Element_Offset (Each) - 1));
                     end loop;

                     declare
                        Plain : constant String := plain_Name (Symbol);
                     begin
                        if Plain /= ""
                        then
                           Result.include (Plain);
                        end if;
                     end;
                  end;

                  Cursor := Cursor + 1;
               end loop;

               free  (Table);
               close (File);
               return Result;
            end;
         end;

      exception
         when others =>
            if is_Open (File)
            then
               close (File);
            end if;

            return Header.Name_Sets.empty_Set;
      end read_Names;

   begin
      Time := ada.Directories.modification_Time (Archive);

      if        not the_Archives.contains (Archive)
        or else the_Archives (Archive).Time /= Time
      then
         the_Archives.include (Archive, (Time, read_Names));
      end if;

      return the_Archives (Archive).Names;

   exception
      when ada.IO_Exceptions.name_Error
         | ada.IO_Exceptions.use_Error =>
         return Header.Name_Sets.empty_Set;
   end archived_Names;



   function Archivers (Names : in Header.Name_Set;   Folders : in Filenames.Vector) return Count_Maps.Map
   is
      use ada.Directories;

      Result : Count_Maps.Map;
      Done   : Header.Name_Set;     -- The real names of the folders read.


      procedure add (Each : in Directory_Entry_Type)
      is
         File  : constant String := full_Name (Each);
         Count :          Natural := 0;
      begin
         if exists (File (File'First .. File'Last - 1) & "so")     -- '-l' takes that.
         then
            return;
         end if;

         declare
            Defined : constant Header.Name_Set := archived_Names (File);
         begin
            for Name of Names
            loop
               if Defined.contains (Name)
               then
                  Count := Count + 1;
               end if;
            end loop;
         end;

         if Count > 0
         then
            Result.include (File, Count);
         end if;
      end add;

   begin
      for Folder of Folders
      loop
         if         exists (Folder)
           and then Kind (Folder) = Directory
           and then not Done.contains (real_Name (Folder))
         then
            Done.include (real_Name (Folder));
            search (Folder, "lib*.a", [ordinary_File => True, others => False], add'Access);
         end if;
      end loop;

      return Result;
   end Archivers;



   function Exporters (Names : in Header.Name_Set;   Folders : in Filenames.Vector) return Count_Maps.Map
   is
      State : constant String := State_of (Folders);
   begin
      if        Keys = null
        or else index_State /= State
      then
         read_Index (Folders);
         index_State := to_unbounded_String (State);
      end if;

      declare
         type Count_Array is array (Natural range <>) of Natural;
         type Counts_Access is access Count_Array;
         procedure free is new ada.Unchecked_Deallocation (Count_Array, Counts_Access);

         Counts : Counts_Access := new Count_Array'(0 .. Natural (the_Libraries.Length) => 0);     -- On the heap, as there may be 65,536.
         Result : Count_Maps.Map;
      begin
         for Name of Names
         loop
            declare
               Hash  : constant Unsigned_64 := Hash_of (Name);
               First : Positive             := 1;
               Last  : Positive             := Key_Count + 1;
               Mid   : Positive;
            begin
               while First < Last     -- The first key of the Hash, or after it.
               loop
                  Mid := (First + Last) / 2;

                  if Keys (Mid) < Hash
                  then
                     First := Mid + 1;
                  else
                     Last  := Mid;
                  end if;
               end loop;

               while         First <= Key_Count
                 and then (Keys (First) and not Low) = Hash
               loop
                  Counts (Natural (Keys (First) and Low)) := Counts (Natural (Keys (First) and Low)) + 1;
                  First := First + 1;
               end loop;
            end;
         end loop;

         for Each in Counts'Range
         loop
            if Counts (Each) > 0
            then
               Result.insert (the_Libraries (the_Libraries.first_Index + Each), Counts (Each));
            end if;
         end loop;

         free (Counts);
         return Result;
      end;
   end Exporters;


end swig4ada_GUI.Exports;
