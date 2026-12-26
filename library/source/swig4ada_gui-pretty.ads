with
     swig4ada_GUI.Filenames;


package swig4ada_GUI.Pretty
--
-- The pretty printers of the system, by which the specs and bodies which swig4ada writes, and
-- its wrapper, are laid out to be read, as they are found on the PATH: of Ada 'gnatpp', else
-- 'gnatformat'; of C and of C++ 'clang-format', else 'astyle', else, of C alone, GNU's
-- 'indent'. Each lays out a file in place, in its own style, or in that which a file of its
-- own sets ('.clang-format', in the folder of the wrapper or one above it), and changes
-- nothing else of it: gnatpp reads but the syntax ('--syntax-only'), so that it does not
-- change the case of a name to that of its declaration, and clang-format does not sort the
-- includes, as their order may matter. A file which a printer can not read, as one with an
-- error, is left as it was.
--
is
   function ada_Printer                     return String;
   --
   -- The name of that of Ada, as the PATH has it ('gnatpp'), else "".

   function c_Printer (is_CPP : in Boolean) return String;
   --
   -- The name of that of C, or of C++ where is_CPP ('clang-format'), else "".


   function Command  (Units       : in Filenames.Vector;
                      Wrapper     : in String;
                      ada_Program : in String;
                      c_Program   : in String) return String;
   --
   -- That which lays out the Units (the full names of the specs and bodies) by the ada_Program,
   -- and the Wrapper (its full name, else "") by the c_Program, as a program and its words, for
   -- Generator.run: those of Ada in as many runs at once as there are processors, as gnatpp
   -- takes the files which it is given in turn, and the wrapper meanwhile, so that it takes
   -- about the time of the slowest. A program is one which ada_Printer or c_Printer gives, or
   -- one of the same simple name, else "" for none. The Command is "" where there is nothing
   -- for a program to do. It ends with an exit status which is not zero where a program
   -- failed, as on a file which it can not read.

   function Printers (Units       : in Filenames.Vector;
                      Wrapper     : in String;
                      ada_Program : in String;
                      c_Program   : in String) return String;
   --
   -- What the Command lays out, by which programs, as a message tells it: 'the specs by gnatpp
   -- and the wrapper by clang-format'. It is "" where the Command is.

   function Report (Output : in String) return String;
   --
   -- The lines of the Output of the Command which tell of a failure, each with 'Pretty printing:
   -- ' ahead, so that one which begins with a place ('2:16: Cannot parse') is not taken for that
   -- of a message about a file. Not gnatpp's note of GNATformat, which it gives at each run.


end swig4ada_GUI.Pretty;
