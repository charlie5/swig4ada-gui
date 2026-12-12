with
     GNAT.Regpat,
     ada.Directories,
     ada.Strings.maps;


package body swig4ada_GUI.Generator
is
   use ada.Strings.unbounded;


   --------------
   --- Attributes
   --

   function is_Running (Self : in Item) return Boolean
   is
   begin
      return Self.Running;
   end is_Running;



   function exit_Status (Self : in Item) return Integer
   is
   begin
      return Self.Status;
   end exit_Status;


   --------------
   --- Operations
   --

   procedure spawn (Self : in out Item;   Program       : in     String;
                                          the_Arguments : in out GNAT.OS_Lib.Argument_List;
                                          in_Folder     : in     String)
   --
   -- The Arguments are freed.
   --
   is
      use
           GNAT.OS_Lib,
           ada.Directories;

      prior_Folder : constant String := current_Directory;


      procedure clean_up
      is
      begin
         set_Directory (prior_Folder);

         for Each of the_Arguments
         loop
            free (Each);
         end loop;
      end clean_up;

   begin
      -- GNAT.Expect can not be told of a folder to run in, so the GUI visits it for the spawn.
      --
      set_Directory (in_Folder);

      GNAT.Expect.non_blocking_Spawn (Self.Process,
                                      Command    => Program,
                                      Args       => the_Arguments,
                                      Err_to_Out => True);
      Self.Running := True;
      clean_up;

   exception
      when GNAT.Expect.invalid_Process =>
         clean_up;
         raise not_Found with "'" & Program & "' could not be run. Is it on the PATH?";

      when others =>
         clean_up;
         raise;
   end spawn;



   procedure start (Self : in out Item;   Filename : in String;
                                          Options  : in String)
   is
      use
           GNAT.OS_Lib,
           ada.Directories;

      the_Arguments : Argument_List := [new String' ("-ada")]
                                     & to_Arguments (Options)
                                     & [new String' (simple_Name (Filename))];
   begin
      Self.spawn ("swig4ada", the_Arguments, in_Folder => containing_Directory (Filename));
   end start;



   procedure run (Self : in out Item;   Command   : in String;
                                        in_Folder : in String)
   is
      use GNAT.OS_Lib;

      the_Words : Argument_List := to_Arguments (Command);
   begin
      if the_Words'Length = 0
      then
         raise constraint_Error with "No command is given.";
      end if;

      declare
         Program       : constant String        := the_Words (the_Words'First).all;
         the_Arguments :          Argument_List := the_Words (the_Words'First + 1 .. the_Words'Last);
      begin
         free (the_Words (the_Words'First));
         Self.spawn (Program, the_Arguments, in_Folder);
      end;
   end run;



   any_Output : constant GNAT.Regpat.Pattern_Matcher := GNAT.Regpat.compile (".+", GNAT.Regpat.single_Line);
   --
   -- Matches across line ends.


   procedure gather (Self : in out Item;   Output : out unbounded_String)
   is
      use GNAT.Expect;

      Match : Expect_Match;
   begin
      Output := null_unbounded_String;

      if not Self.Running
      then
         return;
      end if;

      loop
         expect (Self.Process, Match, any_Output, Timeout => 0);
         exit when Match = expect_Timeout;

         append (Output, expect_Out (Self.Process));
      end loop;

   exception
      when process_Died =>     -- The output has ended.
         Self.Running := False;
         close (Self.Process, Self.Status);
   end gather;



   procedure stop (Self : in out Item)
   is
   begin
      if Self.Running
      then
         Self.Running := False;
         GNAT.Expect.close (Self.Process, Self.Status);
      end if;
   end stop;



   function to_Arguments (Options : in String) return GNAT.OS_Lib.Argument_List
   is
      no_Quote : constant Character := ' ';

      Result   : GNAT.OS_Lib.Argument_List (1 .. Options'Length);
      Count    : Natural          := 0;

      Argument : unbounded_String;
      Within   : Boolean          := False;        -- True when in an argument, which may be an empty one in quotes.
      Quote    : Character        := no_Quote;     -- The quote which the argument is within.
      Escaped  : Boolean          := False;


      procedure end_Argument
      is
      begin
         if Within
         then
            Count          := Count + 1;
            Result (Count) := new String' (to_String (Argument));
            Argument       := null_unbounded_String;
            Within         := False;
         end if;
      end end_Argument;

   begin
      for Each of Options
      loop
         if Escaped
         then
            append (Argument, Each);
            Escaped := False;

         elsif         Each   = '\'
              and then Quote /= '''
         then
            Escaped := True;
            Within  := True;

         elsif Quote /= no_Quote
         then
            if Each = Quote
            then   Quote := no_Quote;
            else   append (Argument, Each);
            end if;

         elsif        Each = '"'
              or else Each = '''
         then
            Quote  := Each;
            Within := True;

         elsif Each = ' '
         then
            end_Argument;

         else
            append (Argument, Each);
            Within := True;
         end if;
      end loop;

      end_Argument;
      return Result (1 .. Count);
   end to_Arguments;



   function library_Folder return String
   is
      use GNAT.OS_Lib;

      Blanks    : constant ada.Strings.maps.Character_set := ada.Strings.maps.to_Set (' ' & ASCII.CR & ASCII.LF);

      Program   :          GNAT.OS_Lib.String_Access      := Locate_Exec_On_Path ("swig4ada");
      Arguments :          Argument_List                  := [1 => new String'("-swiglib")];
      Status    : aliased  Integer                        := 1;
      Output    :          unbounded_String;
   begin
      if Program /= null
      then
         begin
            Output := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program.all, Arguments,
                                                                           Input  => "",
                                                                           Status => Status'Access));
         exception
            when GNAT.Expect.Invalid_Process =>
               Status := 1;
         end;
      end if;

      free (Program);
      free (Arguments (1));

      return (if Status = 0 then to_String (trim (Output, Blanks, Blanks))     -- Get_Command_Output drops the last line feed, but does not say that it will.
                            else "");
   end library_Folder;



   function to_Option (Argument : in String) return String
   is
      Result : unbounded_String;
   begin
      if         Argument /= ""
        and then (for all Each of Argument => Each not in ' ' | '"' | ''' | '\')
      then
         return Argument;
      end if;

      for Each of Argument
      loop
         if Each in '"' | '\'
         then
            append (Result, '\');
         end if;

         append (Result, Each);
      end loop;

      return '"' & to_String (Result) & '"';
   end to_Option;


end swig4ada_GUI.Generator;
